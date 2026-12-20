import 'dart:typed_data';

/// The sides of a product the owner can photograph, in turning order.
/// The front is needed; the others are optional.
const productSides = ['front', 'right', 'back', 'left'];

/// A product photo as saved in Firestore: the picture (JPEG, small) and
/// its cut-out shape (PNG, transparent outside the product). Without a
/// shape the whole photo is shown. Two small files instead of one big
/// transparent PNG: four sides then fit easily in one document (1 MB).
class CutoutPhoto {
  const CutoutPhoto(this.jpeg, [this.mask]);

  final Uint8List jpeg;
  final Uint8List? mask;

  int get bytes => jpeg.length + (mask?.length ?? 0);
}

/// What the AI did with a new photo.
class PhotoCut {
  const PhotoCut(this.photo, {required this.foundProduct, this.aiReady = true});

  final CutoutPhoto photo;

  /// The AI found the product and removed the background.
  final bool foundProduct;

  /// False the first time, while the phone downloads the AI (needs the
  /// internet once): the whole photo is used meanwhile.
  final bool aiReady;
}
