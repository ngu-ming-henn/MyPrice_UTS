import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:smartshop/core/utils/photo_cut.dart';

/// What the AI gives back: the product (a red pack) on a see-through
/// background.
Uint8List aiCutOut() {
  final picture = img.Image(width: 1200, height: 900, numChannels: 4);
  for (final p in picture) {
    final inside = p.x >= 400 && p.x < 800 && p.y >= 150 && p.y < 750;
    p
      ..r = inside ? 220 : 0
      ..g = inside ? (p.y % 40) + 30 : 0
      ..b = inside ? 40 : 0
      ..a = inside ? 255 : 0;
  }
  return img.encodePng(picture);
}

void main() {
  test('crops to the product, keeps its shape, and stays small', () {
    final cut = cutOutPhoto(aiCutOut());
    expect(cut.foundProduct, isTrue);
    final colours = img.decodeJpg(cut.photo.jpeg)!;
    final shape = img.decodePng(cut.photo.mask!)!;
    // Cropped to the 400 x 600 pack (+ a little margin), then 480 px tall.
    expect(colours.height, productPhotoSize);
    expect(colours.width, lessThan(colours.height));
    expect(shape.width, colours.width);
    // Corners see-through, the middle solid.
    expect(shape.getPixel(1, 1).a, 0);
    expect(shape.getPixel(colours.width ~/ 2, colours.height ~/ 2).a, 255);
    // Four sides fit easily in one Firestore document (1 MB).
    expect(cut.photo.bytes, lessThan(60 * 1024));
  });

  test('a plain photo (AI not ready) is kept whole', () {
    final photo = img.encodeJpg(img.Image(width: 1200, height: 600));
    final cut = cutOutPhoto(photo);
    expect(cut.foundProduct, isFalse);
    expect(cut.photo.mask, isNull);
    final colours = img.decodeJpg(cut.photo.jpeg)!;
    expect(colours.width, productPhotoSize); // 1200 x 600 -> 480 x 240
    expect(colours.height, 240);
  });

  test('an empty cut-out (no product found) keeps the whole photo', () {
    final empty = img.encodePng(
      img.Image(width: 300, height: 300, numChannels: 4),
    );
    final cut = cutOutPhoto(empty);
    expect(cut.foundProduct, isFalse);
    expect(cut.photo.mask, isNull);
  });

  test('the list thumbnail keeps the shape', () {
    final thumb = thumbnailOf(cutOutPhoto(aiCutOut()).photo);
    final colours = img.decodeJpg(thumb.jpeg)!;
    final shape = img.decodePng(thumb.mask!)!;
    expect(colours.height, productThumbSize);
    expect(shape.getPixel(0, 0).a, 0);
    expect(shape.getPixel(colours.width ~/ 2, colours.height ~/ 2).a, 255);
    expect(thumb.bytes, lessThan(16 * 1024));
  });

  group("tidying the AI's shape", () {
    // A 100 x 100 photo: a pack from (20,20) to (80,80) with a white label
    // (40..50) the AI took for background, a big window (55..78 wide), and
    // a speck of table at (5,5).
    img.Image shape() {
      final cut = img.Image(width: 100, height: 100, numChannels: 4);
      for (final p in cut) {
        final pack = p.x >= 20 && p.x < 80 && p.y >= 20 && p.y < 80;
        final label = p.x >= 40 && p.x < 50 && p.y >= 40 && p.y < 50;
        final window = p.x >= 55 && p.x < 78 && p.y >= 25 && p.y < 75;
        final speck = p.x >= 4 && p.x < 7 && p.y >= 4 && p.y < 7;
        final solid = (pack && !label && !window) || speck;
        p
          ..r = solid ? 200 : 0
          ..a = solid ? 255 : 0;
      }
      return cut;
    }

    final photo = img.Image(width: 100, height: 100)
      ..clear(img.ColorRgb8(250, 250, 250));

    test('specks of background are dropped', () {
      final tidy = tidyShape(shape());
      expect(tidy.getPixel(5, 5).a, 0);
      expect(tidy.getPixel(30, 30).a, 255);
      // Without the photo, holes stay as they are.
      expect(tidy.getPixel(45, 45).a, 0);
    });

    test('a small hole is filled with the photo, a big one stays', () {
      final tidy = tidyShape(shape(), colours: photo);
      expect(tidy.getPixel(45, 45).a, 255);
      expect(tidy.getPixel(45, 45).r, 250);
      expect(tidy.getPixel(65, 50).a, 0); // the window (40% of the pack)
    });

    test('the crop leaves the speck out', () {
      final cut = cutOutPhoto(
        img.encodePng(shape()),
        original: img.encodePng(photo),
      );
      final colours = img.decodeJpg(cut.photo.jpeg)!;
      // Square pack (+ margin), not stretched to the speck in the corner.
      expect(colours.width, closeTo(colours.height, 2));
    });
  });
}
