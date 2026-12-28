import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../models/product_photo.dart';

/// Longest side of a saved product photo: sharp on the product page of a
/// phone with a sharp screen; four sides still fit in one document.
const productPhotoSize = 720;

/// Longest side of the small photo in lists and cards (about the size it
/// is drawn on a phone, so it is not blurry).
const productThumbSize = 280;

/// Turns the AI's cut-out (a PNG, transparent around the product) or a
/// plain photo into a small [CutoutPhoto]: cropped to the product with a
/// little margin, at most [size] px, gently touched up ([touchUp],
/// [sharpen]), saved as a JPEG plus its shape. The AI's shape is tidied
/// first ([tidyShape]); with the [original] photo, small holes in the
/// product are filled with its colours. [foundProduct] in the result is
/// false when nothing solid was found; then the whole photo is kept.
/// Runs off the main thread (pure Dart).
({CutoutPhoto photo, bool foundProduct}) cutOutPhoto(
  Uint8List bytes, {
  int size = productPhotoSize,
  Uint8List? original,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Not a picture');
  // Phone cameras save sideways with a "rotate me" tag: turn it upright.
  var source = img.bakeOrientation(decoded);
  img.Image? colours;
  if (source.hasAlpha) {
    final photo = original == null ? null : img.decodeImage(original);
    colours = photo == null ? null : img.bakeOrientation(photo);
    source = tidyShape(
      source,
      colours:
          colours != null &&
              colours.width == source.width &&
              colours.height == source.height
          ? colours
          : null,
    );
  }

  // Where the product is: the pixels that are not see-through.
  var minX = source.width, minY = source.height, maxX = -1, maxY = -1;
  if (source.hasAlpha) {
    for (final p in source) {
      if (p.a > 32) {
        minX = math.min(minX, p.x);
        maxX = math.max(maxX, p.x);
        minY = math.min(minY, p.y);
        maxY = math.max(maxY, p.y);
      }
    }
  }
  final area = (maxX - minX + 1) * (maxY - minY + 1);
  final found =
      source.hasAlpha &&
      maxX >= 0 &&
      area > source.width * source.height * 0.01;

  // Nothing found in the AI's cut-out: the whole original photo instead.
  var picture = found ? source : (colours ?? source);
  if (found) {
    final margin = (math.max(maxX - minX, maxY - minY) * 0.06).round();
    final x = math.max(0, minX - margin);
    final y = math.max(0, minY - margin);
    picture = img.copyCrop(
      source,
      x: x,
      y: y,
      width: math.min(source.width, maxX + margin + 1) - x,
      height: math.min(source.height, maxY + margin + 1) - y,
    );
    // Before resizing, so the soft edge never takes in black.
    picture = bleedColours(picture);
  }
  picture = _shrink(picture, size);
  picture = sharpen(touchUp(picture));
  return (photo: _split(picture, withShape: found), foundProduct: found);
}

/// [picture] at most [size] px on its longest side.
img.Image _shrink(img.Image picture, int size) {
  final scale = size / math.max(picture.width, picture.height);
  if (scale >= 1) return picture;
  return img.copyResize(
    picture,
    width: (picture.width * scale).round(),
    height: (picture.height * scale).round(),
    interpolation: img.Interpolation.average,
  );
}

/// A gentle touch-up for photos taken under the shop's lights, which look
/// flat: the product's darkest and brightest 1% move towards black and
/// white (at most 40 of 255 steps each, three quarters of the way) and the
/// colours get a little livelier. Only the product decides, not the
/// see-through background. Changes [picture].
img.Image touchUp(img.Image picture) {
  final top = picture.maxChannelValue.toDouble();
  num light(img.Pixel p) => 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
  final levels = List<int>.filled(256, 0);
  var count = 0;
  for (final p in picture) {
    if (picture.hasAlpha && p.a < top / 2) continue;
    levels[(light(p) * 255 / top).round().clamp(0, 255)]++;
    count++;
  }
  if (count < 64) return picture;
  int level(double share) {
    var sum = 0;
    for (var i = 0; i < 256; i++) {
      sum += levels[i];
      if (sum >= count * share) return i;
    }
    return 255;
  }

  final low = level(0.01) * top / 255;
  final high = math.max(level(0.99) * top / 255, low + 1);
  final step = top * 40 / 255;
  final newLow = math.max(0.0, low - step);
  final newHigh = math.min(top, high + step);
  final gain = (newHigh - newLow) / (high - low);
  for (final p in picture) {
    final grey = light(p);
    double fix(num c) {
      final lively = grey + (c - grey) * 1.12;
      final stretched = newLow + (lively - low) * gain;
      return (lively + (stretched - lively) * 0.75).clamp(0, top).toDouble();
    }

    p
      ..r = fix(p.r)
      ..g = fix(p.g)
      ..b = fix(p.b);
  }
  return picture;
}

/// Unsharp mask: the edges a little crisper after shrinking. Changes
/// [picture]; see-through pixels should hold the product's colours first
/// ([bleedColours]).
img.Image sharpen(img.Image picture, {double amount = 0.6}) {
  final top = picture.maxChannelValue;
  final blurred = img.gaussianBlur(picture.clone(), radius: 1);
  for (final p in picture) {
    final b = blurred.getPixel(p.x, p.y);
    p
      ..r = (p.r + (p.r - b.r) * amount).clamp(0, top)
      ..g = (p.g + (p.g - b.g) * amount).clamp(0, top)
      ..b = (p.b + (p.b - b.b) * amount).clamp(0, top);
  }
  return picture;
}

/// Paints the see-through pixels with the colours of the product beside
/// them (a few pixels out, then its average colour). Resizing, sharpening
/// and JPEG mix neighbouring pixels, so the soft edge keeps the product's
/// colour instead of taking in black (or white): no halo on a light or a
/// dark page. Returns [picture], changed.
img.Image bleedColours(img.Image picture) {
  if (!picture.hasAlpha) return picture;
  final w = picture.width;
  final h = picture.height;
  final faint = picture.maxChannelValue * 0.05;
  final r = Float32List(w * h), g = Float32List(w * h), b = Float32List(w * h);
  final known = Uint8List(w * h);
  var sumR = 0.0, sumG = 0.0, sumB = 0.0, solid = 0;
  for (final p in picture) {
    final i = p.y * w + p.x;
    if (p.a <= faint) continue;
    r[i] = p.r.toDouble();
    g[i] = p.g.toDouble();
    b[i] = p.b.toDouble();
    known[i] = 1;
    sumR += p.r;
    sumG += p.g;
    sumB += p.b;
    solid++;
  }
  if (solid == 0) return picture;
  for (var pass = 0; pass < 8; pass++) {
    final reached = <int>[];
    for (var i = 0; i < w * h; i++) {
      if (known[i] != 0) continue;
      final x = i % w;
      var n = 0;
      var cr = 0.0, cg = 0.0, cb = 0.0;
      for (final j in [
        if (x > 0) i - 1,
        if (x < w - 1) i + 1,
        if (i >= w) i - w,
        if (i < w * (h - 1)) i + w,
      ]) {
        if (known[j] == 0) continue;
        cr += r[j];
        cg += g[j];
        cb += b[j];
        n++;
      }
      if (n == 0) continue;
      r[i] = cr / n;
      g[i] = cg / n;
      b[i] = cb / n;
      reached.add(i);
    }
    if (reached.isEmpty) break;
    for (final i in reached) {
      known[i] = 1;
    }
  }
  for (final p in picture) {
    if (p.a > faint) continue;
    final i = p.y * w + p.x;
    final far = known[i] == 0;
    p
      ..r = far ? sumR / solid : r[i]
      ..g = far ? sumG / solid : g[i]
      ..b = far ? sumB / solid : b[i];
  }
  return picture;
}

/// [cutOutPhoto] for `compute`: the AI's cut-out and the original photo.
({CutoutPhoto photo, bool foundProduct}) cutOutPhotoJob(
  ({Uint8List cut, Uint8List? original}) job,
) => cutOutPhoto(job.cut, original: job.original);

/// Tidies the AI's cut-out shape: drops stray specks (bits of the table
/// or the background), and fills small holes inside the product (white
/// parts of a pack the AI took for background) with the [colours] of the
/// original photo. Big holes, like a mug handle, stay see-through.
img.Image tidyShape(img.Image cut, {img.Image? colours}) {
  final w = cut.width;
  final h = cut.height;
  final half = cut.maxChannelValue / 2;
  final solid = Uint8List(w * h);
  for (final p in cut) {
    if (p.a > half) solid[p.y * w + p.x] = 1;
  }

  // Groups of touching pixels (4 neighbours), each with its size.
  List<int> group(Int32List label, bool Function(int i) member) {
    final sizes = <int>[0];
    final stack = <int>[];
    for (var start = 0; start < w * h; start++) {
      if (label[start] != 0 || !member(start)) continue;
      final id = sizes.length;
      var size = 0;
      label[start] = id;
      stack.add(start);
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        size++;
        final x = i % w;
        for (final j in [
          if (x > 0) i - 1,
          if (x < w - 1) i + 1,
          if (i >= w) i - w,
          if (i < w * (h - 1)) i + w,
        ]) {
          if (label[j] == 0 && member(j)) {
            label[j] = id;
            stack.add(j);
          }
        }
      }
      sizes.add(size);
    }
    return sizes;
  }

  final parts = Int32List(w * h);
  final sizes = group(parts, (i) => solid[i] == 1);
  if (sizes.length < 2) return cut;
  final biggest = sizes.reduce(math.max);
  final out = cut.clone();
  final kept = Uint8List(w * h);
  var keptArea = 0;
  for (var i = 0; i < w * h; i++) {
    if (parts[i] != 0 && sizes[parts[i]] >= biggest * 0.05) {
      kept[i] = 1;
      keptArea++;
    }
  }
  // Specks away.
  for (var i = 0; i < w * h; i++) {
    if (parts[i] != 0 && kept[i] == 0) out.getPixel(i % w, i ~/ w).a = 0;
  }
  if (colours == null) return out;

  // Holes: see-through areas that do not reach the edge of the picture.
  final gaps = Int32List(w * h);
  final gapSizes = group(gaps, (i) => kept[i] == 0);
  final touchesEdge = List<bool>.filled(gapSizes.length, false);
  for (var x = 0; x < w; x++) {
    touchesEdge[gaps[x]] = true;
    touchesEdge[gaps[(h - 1) * w + x]] = true;
  }
  for (var y = 0; y < h; y++) {
    touchesEdge[gaps[y * w]] = true;
    touchesEdge[gaps[y * w + w - 1]] = true;
  }
  for (var i = 0; i < w * h; i++) {
    final gap = gaps[i];
    if (gap == 0 || touchesEdge[gap] || gapSizes[gap] >= keptArea * 0.08) {
      continue;
    }
    final from = colours.getPixel(i % w, i ~/ w);
    out.getPixel(i % w, i ~/ w)
      ..r = from.r
      ..g = from.g
      ..b = from.b
      ..a = out.maxChannelValue;
  }
  return out;
}

/// The small photo for lists, made from a saved one.
CutoutPhoto thumbnailOf(CutoutPhoto photo) {
  var picture = img.decodeJpg(photo.jpeg)!;
  final shape = photo.mask == null ? null : img.decodePng(photo.mask!);
  if (shape != null) {
    picture = picture.convert(numChannels: 4);
    for (final p in picture) {
      p.a = shape.getPixel(p.x, p.y).a;
    }
  }
  picture = sharpen(_shrink(picture, productThumbSize), amount: 0.4);
  return _split(picture, withShape: shape != null);
}

/// JPEG of the colours plus a PNG of the shape only (all black, the
/// see-through part transparent; tiny). With a shape the JPEG keeps the
/// product's own colours up to the soft edge ([bleedColours]), so the
/// edge blends into whatever page it is drawn on; without one, see-through
/// parts are laid on white.
CutoutPhoto _split(img.Image picture, {required bool withShape}) {
  final colours = img.Image(width: picture.width, height: picture.height);
  img.Image? shape;
  if (withShape) {
    shape = img.Image(
      width: picture.width,
      height: picture.height,
      numChannels: 4,
    );
  }
  final top = picture.maxChannelValue;
  for (final p in picture) {
    final a = picture.hasAlpha ? p.a / top : 1.0;
    final see = withShape ? 0.0 : 1 - a;
    int colour(num c) => (c * 255 / top * (1 - see) + 255 * see).round();
    colours.setPixelRgb(p.x, p.y, colour(p.r), colour(p.g), colour(p.b));
    shape?.setPixelRgba(p.x, p.y, 0, 0, 0, (a * 255).round());
  }
  return CutoutPhoto(
    img.encodeJpg(colours, quality: 86),
    shape == null ? null : img.encodePng(shape, level: 9),
  );
}
