import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_subject_segmentation/google_mlkit_subject_segmentation.dart';
import 'package:image_picker/image_picker.dart';

import '../core/utils/photo_cut.dart';
import '../models/product_photo.dart';

/// ✨ AI product photos: the owner snaps a side of a product and Google ML
/// Kit (on the phone, free, offline after the first download) removes the
/// background, so the product looks like a clean pack in the app and the
/// 3D picture can use its shape. Only ViewModels use this.
class ProductPhotoService {
  SubjectSegmenter? _segmenter;

  /// The camera (or the gallery): the photo's file. Null when the owner
  /// cancels.
  Future<String?> pick({required bool camera}) async {
    final photo = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      // Enough for a 480 px product photo; quick for the AI.
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 90,
    );
    return photo?.path;
  }

  /// Removes the background from the photo at [path] (from [pick]) and
  /// makes the small saved version. Without the AI (first use, still
  /// downloading) the whole photo is kept.
  Future<PhotoCut> cutOut(String path) async {
    Uint8List? cutOut;
    var aiReady = true;
    try {
      _segmenter ??= SubjectSegmenter(
        options: SubjectSegmenterOptions(
          enableForegroundBitmap: true,
          enableForegroundConfidenceMask: false,
          enableMultipleSubjects: SubjectResultOptions(
            enableConfidenceMask: false,
            enableSubjectBitmap: false,
          ),
        ),
      );
      final result = await _segmenter!.processImage(
        InputImage.fromFilePath(path),
      );
      cutOut = result.foregroundBitmap;
    } on PlatformException catch (e) {
      // "Waiting for the ... module to be downloaded": first use.
      aiReady = false;
      debugPrint('AI cut-out not ready: ${e.message}');
    } on MissingPluginException {
      aiReady = false;
    }
    final original = await File(path).readAsBytes();
    final cut = await compute(cutOutPhotoJob, (
      cut: cutOut ?? original,
      // Its colours fill small holes the AI left in the product.
      original: cutOut == null ? null : original,
    ));
    return PhotoCut(
      cut.photo,
      foundProduct: cut.foundProduct,
      aiReady: aiReady,
    );
  }

  /// The small photo for lists, from the first side.
  Future<CutoutPhoto> thumbnail(CutoutPhoto photo) =>
      compute(thumbnailOf, photo);

  Future<void> dispose() async => _segmenter?.close();
}
