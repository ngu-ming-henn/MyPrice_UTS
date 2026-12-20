import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:smartshop/core/utils/photo_cut.dart';
import 'package:smartshop/widgets/cutout_image.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the saved photo is see-through again around the product', (
    tester,
  ) async {
    final cutOut = img.Image(width: 300, height: 300, numChannels: 4);
    for (final p in cutOut) {
      final inside = p.x >= 100 && p.x < 200 && p.y >= 50 && p.y < 250;
      p
        ..r = inside ? 200 : 0
        ..g = inside ? 30 : 0
        ..b = inside ? 30 : 0
        ..a = inside ? 255 : 0;
    }
    final photo = cutOutPhoto(img.encodePng(cutOut)).photo;
    final pixels = await tester.runAsync(() async {
      final stream = CutoutImage(
        photo,
        cacheKey: 'test',
      ).resolve(ImageConfiguration.empty);
      final loaded = Completer<ImageInfo>();
      stream.addListener(
        ImageStreamListener((info, _) => loaded.complete(info)),
      );
      final image = (await loaded.future).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return (data!, image.width, image.height);
    });
    final (data, w, h) = pixels!;
    int alphaAt(int x, int y) => data.getUint8((y * w + x) * 4 + 3);
    expect(alphaAt(0, 0), 0); // corner: background gone
    expect(alphaAt(w ~/ 2, h ~/ 2), 255); // middle: the product
  });
}
