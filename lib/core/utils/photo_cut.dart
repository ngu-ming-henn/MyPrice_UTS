import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../models/product_photo.dart';

/// Longest side of a saved product photo (sharp on the product page).
const productPhotoSize = 480;

/// Longest side of the small photo in lists and cards.
const productThumbSize = 200;

/// Turns the AI's cut-out (a PNG, transparent around the product) or a
/// plain photo into a small [CutoutPhoto]: cropped to the product with a
/// little margin, at most [size] px, saved as a JPEG plus its shape.
/// The AI's shape is tidied first ([tidyShape]); with the [original]
/// photo, small holes in the product are filled with its colours.
/// [foundProduct] in the result is false when nothing solid was found;
/// then the whole photo is kept. Runs off the main thread (pure Dart).
({CutoutPhoto photo, bool foundProduct}) cutOutPhoto(
  Uint8List bytes, {
  int size = productPhotoSize,
  Uint8List? original,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Not a picture');
  // Phone cameras save sideways with a "rotate me" tag: turn it upright.
  var source = img.bakeOrientation(decoded);
  if (source.hasAlpha) {
    final photo = original == null ? null : img.decodeImage(original);
    final colours = photo == null ? null : img.bakeOrientation(photo);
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

  var picture = source;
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
  }
  final scale = size / math.max(picture.width, picture.height);
  if (scale < 1) {
    picture = img.copyResize(
      picture,
      width: (picture.width * scale).round(),
      height: (picture.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }
  return (photo: _split(picture, withShape: found), foundProduct: found);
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
  final scale = productThumbSize / math.max(picture.width, picture.height);
  if (scale < 1) {
    picture = img.copyResize(
      picture,
      width: (picture.width * scale).round(),
      height: (picture.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }
  return _split(picture, withShape: shape != null);
}

/// JPEG of the colours (on white, so soft edges stay clean) plus a PNG of
/// the shape only (all black, the see-through part transparent; tiny).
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
  for (final p in picture) {
    final a = picture.hasAlpha ? p.a / p.maxChannelValue : 1.0;
    int onWhite(num c) => (c * a + 255 * (1 - a)).round();
    colours.setPixelRgb(p.x, p.y, onWhite(p.r), onWhite(p.g), onWhite(p.b));
    shape?.setPixelRgba(p.x, p.y, 0, 0, 0, (a * 255).round());
  }
  return CutoutPhoto(
    img.encodeJpg(colours, quality: 82),
    shape == null ? null : img.encodePng(shape, level: 9),
  );
}
