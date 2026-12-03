import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../models/product_photo.dart';

/// Shows a saved [CutoutPhoto]: the JPEG drawn only where its shape is, so
/// the background is transparent again (done by the phone's graphics
/// engine, no extra file). [cacheKey] names the photo, e.g.
/// "SK-000004/front/1733200000000"; a new version gives a new key.
@immutable
class CutoutImage extends ImageProvider<CutoutImage> {
  const CutoutImage(this.photo, {required this.cacheKey});

  final CutoutPhoto photo;
  final String cacheKey;

  @override
  Future<CutoutImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    CutoutImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_compose(decode));

  Future<ImageInfo> _compose(ImageDecoderCallback decode) async {
    Future<ui.Image> image(Uint8List bytes) async {
      final codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
      return (await codec.getNextFrame()).image;
    }

    final colours = await image(photo.jpeg);
    final mask = photo.mask;
    if (mask == null) return ImageInfo(image: colours);
    final shape = await image(mask);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(shape, ui.Offset.zero, ui.Paint());
    // Keep the colours only where the shape is solid.
    canvas.drawImage(
      colours,
      ui.Offset.zero,
      ui.Paint()..blendMode = ui.BlendMode.srcIn,
    );
    final picture = recorder.endRecording();
    final result = await picture.toImage(colours.width, colours.height);
    picture.dispose();
    colours.dispose();
    shape.dispose();
    return ImageInfo(image: result);
  }

  @override
  bool operator ==(Object other) =>
      other is CutoutImage && other.cacheKey == cacheKey;

  @override
  int get hashCode => cacheKey.hashCode;
}
