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
/// [foundProduct] in the result is false when nothing solid was found;
/// then the whole photo is kept. Runs off the main thread (pure Dart).
({CutoutPhoto photo, bool foundProduct}) cutOutPhoto(
  Uint8List bytes, {
  int size = productPhotoSize,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Not a picture');
  // Phone cameras save sideways with a "rotate me" tag: turn it upright.
  final source = img.bakeOrientation(decoded);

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
