import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photoforge/models/image_filter.dart';
import 'package:photoforge/services/product_render.dart';

Uint8List _solidImage(int width, int height, int r, int g, int b) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  return Uint8List.fromList(img.encodePng(image));
}

ProductRenderRequest _request(
  Uint8List bytes, {
  CatalogFormat format = CatalogFormat.square,
  int background = 0xffffffff,
  double margin = 0.1,
  ImageFilter filter = ImageFilter.original,
  double brightness = 0.0,
}) => ProductRenderRequest(
  bytes: bytes,
  format: format,
  background: background,
  margin: margin,
  brightness: brightness,
  contrast: 1.0,
  saturation: 1.0,
  warmth: 0.0,
  vignette: 0.0,
  filter: filter,
);

void main() {
  test('catalog formats expose Arabic labels and target dimensions', () {
    expect(CatalogFormat.square.dimensions, (1600, 1600));
    expect(CatalogFormat.portrait.dimensions, (1280, 1600));
    expect(CatalogFormat.story.dimensions, (900, 1600));
    expect(CatalogFormat.landscape.dimensions, (1600, 900));
    expect(CatalogFormat.original.dimensions, isNull);
    expect(CatalogFormat.square.label, contains('1:1'));
  });

  test('renders square product card with background and centered product', () {
    final source = _solidImage(120, 80, 200, 30, 30);
    final output = renderProduct(
      _request(source, format: CatalogFormat.square, background: 0xffffff, margin: 0.1),
    );
    final image = img.decodeImage(output)!;
    expect(image.width, 1600);
    expect(image.height, 1600);

    final corner = image.getPixel(0, 0);
    expect(corner.r.toInt(), 255);
    expect(corner.g.toInt(), 255);
    expect(corner.b.toInt(), 255);

    final center = image.getPixel(800, 800);
    expect(center.r.toInt(), greaterThan(150));
    expect(center.g.toInt(), lessThan(80));
  });

  test('letterboxes a square photo into portrait with the chosen color', () {
    final source = _solidImage(100, 100, 20, 120, 220);
    final output = renderProduct(
      _request(source, format: CatalogFormat.portrait, background: 0x14243c, margin: 0.05),
    );
    final image = img.decodeImage(output)!;
    expect(image.width, 1280);
    expect(image.height, 1600);

    final top = image.getPixel(640, 5);
    expect(top.r.toInt(), 0x14);
    expect(top.g.toInt(), 0x24);
    expect(top.b.toInt(), 0x3c);

    final center = image.getPixel(640, 800);
    expect(center.b.toInt(), greaterThan(180));
    expect(center.r.toInt(), lessThan(60));
  });

  test('keeps original dimensions and applies grayscale filter', () {
    final source = _solidImage(60, 40, 220, 40, 40);
    final output = renderProduct(
      _request(
        source,
        format: CatalogFormat.original,
        filter: ImageFilter.blackAndWhite,
      ),
    );
    final image = img.decodeImage(output)!;
    expect(image.width, 60);
    expect(image.height, 40);
    final pixel = image.getPixel(30, 20);
    expect(pixel.r.toInt(), pixel.g.toInt());
    expect(pixel.g.toInt(), pixel.b.toInt());
  });
}
