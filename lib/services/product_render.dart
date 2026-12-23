import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../models/image_filter.dart';
import 'image_processing.dart';

enum CatalogFormat { original, square, portrait, story, landscape }

extension CatalogFormatDetails on CatalogFormat {
  String get label => switch (this) {
    CatalogFormat.original => 'الأصلي',
    CatalogFormat.square => '1:1 مربع',
    CatalogFormat.portrait => '4:5 عمودي',
    CatalogFormat.story => '9:16 قصة',
    CatalogFormat.landscape => '16:9 أفقي',
  };

  String get hint => switch (this) {
    CatalogFormat.original => 'بدون قالب',
    CatalogFormat.square => 'منشورات إنستجرام وفيسبوك',
    CatalogFormat.portrait => 'منشورات خلاصة إنستجرام',
    CatalogFormat.story => 'قصص وستوري وتيك توك',
    CatalogFormat.landscape => 'بانرات ومواقع',
  };

  (int, int)? get dimensions => switch (this) {
    CatalogFormat.original => null,
    CatalogFormat.square => (1600, 1600),
    CatalogFormat.portrait => (1280, 1600),
    CatalogFormat.story => (900, 1600),
    CatalogFormat.landscape => (1600, 900),
  };
}

class ProductRenderRequest {
  final Uint8List bytes;
  final CatalogFormat format;
  final int background;
  final double margin;
  final double brightness;
  final double contrast;
  final double saturation;
  final double warmth;
  final double vignette;
  final ImageFilter filter;

  const ProductRenderRequest({
    required this.bytes,
    required this.format,
    required this.background,
    required this.margin,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.warmth,
    required this.vignette,
    required this.filter,
  });
}

/// Runs in a background isolate. Fits the whole product photo inside the
/// catalog canvas with the chosen background, margin, filter and adjustments.
Uint8List renderProduct(ProductRenderRequest request) {
  final decoded = img.decodeImage(request.bytes);
  if (decoded == null) {
    throw const FormatException('تعذر قراءة الصورة');
  }

  final size = request.format.dimensions;
  if (size == null) {
    final image = img.Image.from(decoded);
    applyEffectsToImage(
      image,
      filter: request.filter,
      brightness: request.brightness,
      contrast: request.contrast,
      saturation: request.saturation,
      warmth: request.warmth,
      vignette: request.vignette,
    );
    return Uint8List.fromList(img.encodePng(image));
  }

  final (width, height) = size;
  final safeMargin = request.margin.clamp(0.0, 0.35);
  final innerWidth = width * (1 - 2 * safeMargin);
  final innerHeight = height * (1 - 2 * safeMargin);
  final scale = (innerWidth / decoded.width)
      .clamp(0.0, innerHeight / decoded.height);
  final targetWidth = (decoded.width * scale).round().clamp(1, width);
  final targetHeight = (decoded.height * scale).round().clamp(1, height);

  // Resize before applying per-pixel effects so large camera photos stay fast.
  final resized = img.copyResize(
    decoded,
    width: targetWidth,
    height: targetHeight,
    interpolation: img.Interpolation.average,
  );
  applyEffectsToImage(
    resized,
    filter: request.filter,
    brightness: request.brightness,
    contrast: request.contrast,
    saturation: request.saturation,
    warmth: request.warmth,
    vignette: request.vignette,
  );

  final canvas = img.Image(width: width, height: height, numChannels: 3);
  img.fill(
    canvas,
    color: img.ColorRgb8(
      (request.background >> 16) & 255,
      (request.background >> 8) & 255,
      request.background & 255,
    ),
  );
  img.compositeImage(
    canvas,
    resized,
    dstX: (width - resized.width) ~/ 2,
    dstY: (height - resized.height) ~/ 2,
  );
  return Uint8List.fromList(img.encodePng(canvas));
}
