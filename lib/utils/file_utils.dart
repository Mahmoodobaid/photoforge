import 'package:flutter/services.dart';

const _gallery = MethodChannel('product_studio/gallery');

/// Saves a PNG to the Android shared media collection.
Future<String> saveImageToGallery(Uint8List imageBytes) async {
  final uri = await _gallery.invokeMethod<String>('savePng', {'bytes': imageBytes});
  if (uri == null) throw StateError('تعذر حفظ الصورة');
  return uri;
}