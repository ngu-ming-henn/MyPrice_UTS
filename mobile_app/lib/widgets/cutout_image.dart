import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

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

/// A cut-out photo that ships with the app: `assets/sample_photos/{slug}.jpg`
/// drawn only where its `.mask.png` is solid (like [CutoutImage]).
@immutable
class AssetCutoutImage extends ImageProvider<AssetCutoutImage> {
  const AssetCutoutImage(this.slug, {this.bundle});

  /// e.g. "nasi_lemak_bungkus".
  final String slug;
  final AssetBundle? bundle;

  @override
  Future<AssetCutoutImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    AssetCutoutImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    final assets = bundle ?? rootBundle;
    Future<Uint8List> bytes(String file) async =>
        (await assets.load('assets/sample_photos/$file')).buffer.asUint8List();
    final photo = CutoutPhoto(
      await bytes('$slug.jpg'),
      await bytes('$slug.mask.png'),
    );
    return CutoutImage(photo, cacheKey: 'asset/$slug')._compose(decode);
  }

  @override
  bool operator ==(Object other) =>
      other is AssetCutoutImage && other.slug == slug;

  @override
  int get hashCode => slug.hashCode;
}
