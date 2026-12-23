import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';

class ImageUtils {
  static Future<File?> cropImage({
    required File sourceFile,
    required ValueChanged<String> onError,
    required VoidCallback onStart,
    required VoidCallback onComplete,
    Color? toolbarColor,
    Color? toolbarWidgetColor,
  }) async {
    onStart();

    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: sourceFile.path,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'قص الصورة',
            toolbarColor: toolbarColor ?? const Color(0xff14243c),
            toolbarWidgetColor: toolbarWidgetColor ?? Colors.white,
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
            hideBottomControls: false,
          ),
          IOSUiSettings(
            title: 'قص الصورة',
            aspectRatioLockEnabled: false,
          ),
        ],
      );
      return croppedFile != null ? File(croppedFile.path) : null;
    } catch (e) {
      onError('تعذر قص الصورة: $e');
      return null;
    } finally {
      onComplete();
    }
  }
}
