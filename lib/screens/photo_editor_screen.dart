import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/image_filter.dart';
import '../services/crop_image.dart';
import '../services/product_render.dart';
import '../utils/file_utils.dart';
import '../widgets/adjustment_slider.dart';
import '../widgets/filter_item.dart';

const _navy = Color(0xff14243c);
const _gold = Color(0xffd6b35a);
const _green = Color(0xff006b60);

class _BackgroundPreset {
  const _BackgroundPreset(this.label, this.color);
  final String label;
  final int color;
}

const _backgrounds = [
  _BackgroundPreset('أبيض', 0xffffffff),
  _BackgroundPreset('كريمي', 0xfffbf7ef),
  _BackgroundPreset('رمادي فاتح', 0xfff0f2f5),
  _BackgroundPreset('بيج', 0xffefe3d3),
  _BackgroundPreset('أخضر فاتح', 0xffe8f3ef),
  _BackgroundPreset('أزرق فاتح', 0xffeaf2fa),
  _BackgroundPreset('وردي فاتح', 0xfffbEEF0),
  _BackgroundPreset('كحلي', 0xff14243c),
  _BackgroundPreset('أسود', 0xff111111),
];

class PhotoEditorScreen extends StatefulWidget {
  const PhotoEditorScreen({super.key});

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  final ImagePicker _picker = ImagePicker();

  File? _sourceFile;
  Uint8List? _originalBytes;
  Uint8List? _renderedBytes;

  CatalogFormat _format = CatalogFormat.square;
  int _background = 0xffffffff;
  double _margin = 0.08;
  ImageFilter _filter = ImageFilter.original;
  double _brightness = 0.0;
  double _contrast = 1.0;
  double _saturation = 1.0;
  double _warmth = 0.0;
  double _vignette = 0.0;

  bool _loading = false;
  bool _rendering = false;
  bool _saving = false;

  int _renderSerial = 0;
  Timer? _debounce;

  bool get _busy => _loading || _saving;
  bool get _hasEdits =>
      _filter != ImageFilter.original ||
      _brightness != 0 ||
      _contrast != 1.0 ||
      _saturation != 1.0 ||
      _warmth != 0 ||
      _vignette != 0 ||
      _format != CatalogFormat.square ||
      _background != 0xffffffff ||
      _margin != 0.08;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_busy) return;
    setState(() => _loading = true);
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 3200,
        maxHeight: 3200,
        imageQuality: 95,
      );
      if (picked == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final bytes = await File(picked.path).readAsBytes();
      if (!mounted) return;
      _debounce?.cancel();
      _renderSerial++;
      setState(() {
        _sourceFile = File(picked.path);
        _originalBytes = bytes;
        _renderedBytes = null;
        _format = CatalogFormat.square;
        _background = 0xffffffff;
        _margin = 0.08;
        _filter = ImageFilter.original;
        _brightness = 0.0;
        _contrast = 1.0;
        _saturation = 1.0;
        _warmth = 0.0;
        _vignette = 0.0;
        _loading = false;
        _rendering = true;
      });
      await _renderNow();
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _showError('تعذر فتح الصورة: $e');
    }
  }

  Future<void> _cropImage() async {
    final source = _sourceFile;
    if (source == null || _busy) return;
    final cropped = await ImageUtils.cropImage(
      sourceFile: source,
      onError: _showError,
      onStart: () {
        if (mounted) setState(() => _loading = true);
      },
      onComplete: () {
        if (mounted) setState(() => _loading = false);
      },
      toolbarColor: _navy,
      toolbarWidgetColor: Colors.white,
    );
    if (cropped == null) return;
    final bytes = await cropped.readAsBytes();
    if (!mounted) return;
    setState(() {
      _sourceFile = cropped;
      _originalBytes = bytes;
    });
    await _renderNow();
  }

  Future<void> _renderNow() async {
    final bytes = _originalBytes;
    if (bytes == null) return;
    _debounce?.cancel();
    final serial = ++_renderSerial;
    if (mounted) setState(() => _rendering = true);
    final request = ProductRenderRequest(
      bytes: bytes,
      format: _format,
      background: _background,
      margin: _margin,
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
      warmth: _warmth,
      vignette: _vignette,
      filter: _filter,
    );
    try {
      final result = await compute(renderProduct, request);
      if (!mounted || serial != _renderSerial) return;
      setState(() {
        _renderedBytes = result;
        _rendering = false;
      });
    } catch (e) {
      if (!mounted || serial != _renderSerial) return;
      setState(() => _rendering = false);
      _showError('تعذر معالجة الصورة: $e');
    }
  }

  void _scheduleRender() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 160), _renderNow);
  }

  void _updateAdjustment(VoidCallback update) {
    setState(() {
      update();
      _rendering = true;
    });
    _scheduleRender();
  }

  void _resetAdjustments() {
    _debounce?.cancel();
    setState(() {
      _filter = ImageFilter.original;
      _brightness = 0.0;
      _contrast = 1.0;
      _saturation = 1.0;
      _warmth = 0.0;
      _vignette = 0.0;
    });
    _renderNow();
  }

  void _resetAll() {
    _debounce?.cancel();
    setState(() {
      _format = CatalogFormat.square;
      _background = 0xffffffff;
      _margin = 0.08;
      _filter = ImageFilter.original;
      _brightness = 0.0;
      _contrast = 1.0;
      _saturation = 1.0;
      _warmth = 0.0;
      _vignette = 0.0;
    });
    _renderNow();
  }

  Future<void> _saveImage() async {
    final bytes = _renderedBytes;
    if (bytes == null || _busy || _rendering) return;
    setState(() => _saving = true);
    try {
      await saveImageToGallery(bytes);
      _showSuccess('تم حفظ الصورة في معرض الهاتف — Pictures/ProductStudio');
    } catch (e) {
      _showError('تعذر حفظ الصورة: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _shareImage() async {
    final bytes = _renderedBytes;
    if (bytes == null || _busy || _rendering) return;
    setState(() => _saving = true);
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/product_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'صورة منتج من مصور منتجاتي – محلات بن عبيد التجارية',
      );
    } catch (e) {
      _showError('تعذر مشاركة الصورة: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'اختر مصدر الصورة',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: _navy),
                title: const Text('المعرض'),
                subtitle: const Text('اختر صورة منتج من صور الهاتف'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: _navy),
                title: const Text('الكاميرا'),
                subtitle: const Text('التقط صورة جديدة للمنتج'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _originalBytes != null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 14,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'مصور منتجاتي',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'محلات بن عبيد التجارية',
              style: TextStyle(fontSize: 11, color: _gold),
            ),
          ],
        ),
        actions: [
          if (hasImage)
            IconButton(
              tooltip: 'قص الصورة',
              icon: const Icon(Icons.crop),
              onPressed: _busy ? null : _cropImage,
            ),
          if (hasImage)
            IconButton(
              tooltip: 'إعادة تعيين الكل',
              icon: const Icon(Icons.restart_alt),
              onPressed: _busy || !_hasEdits ? null : _resetAll,
            ),
          if (hasImage)
            IconButton(
              tooltip: 'حفظ في المعرض',
              icon: const Icon(Icons.save_alt),
              onPressed: _busy || _rendering || _renderedBytes == null
                  ? null
                  : _saveImage,
            ),
        ],
      ),
      body: Column(
        children: [
          if (_loading || _rendering || _saving)
            const LinearProgressIndicator(minHeight: 2, color: _gold),
          Expanded(
            child: hasImage ? _buildEditor() : _buildEmptyState(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: _navy,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Image.asset(
                'assets/app_icon.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.photo_camera_back_outlined,
                  color: _gold,
                  size: 72,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'مصور منتجاتي',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'حوّل صورة منتجك إلى صورة كتالوج احترافية جاهزة للنشر',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54, fontSize: 14),
        ),
        const SizedBox(height: 22),
        _featureTile(
          Icons.crop_rotate,
          'قص وتعديل',
          'قص الصورة، تحكم في السطوع والتباين والألوان والفلاتر.',
        ),
        _featureTile(
          Icons.aspect_ratio,
          'قوالب جاهزة للمنصات',
          'مربع 1:1، عمودي 4:5، قصة 9:16، أفقي 16:9 مع خلفيات وهوامش.',
        ),
        _featureTile(
          Icons.save_alt,
          'حفظ ومشاركة',
          'احفظ الصورة في معرض الهاتف أو شاركها مباشرة.',
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _busy ? null : () => _pickImage(ImageSource.gallery),
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.photo_library_outlined),
          label: const Text(
            'اختر صورة من المعرض',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _busy ? null : () => _pickImage(ImageSource.camera),
          icon: const Icon(Icons.camera_alt_outlined),
          label: const Text('التقط صورة بالكاميرا'),
        ),
        const SizedBox(height: 14),
        const Text(
          'تُحفظ الصور النهائية في معرض الهاتف داخل مجلد Pictures/ProductStudio',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Colors.black45),
        ),
      ],
    );
  }

  Widget _featureTile(IconData icon, String title, String subtitle) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    elevation: 0,
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: ListTile(
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: _green, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    ),
  );

  Widget _buildEditor() {
    return Column(
      children: [
        Expanded(
          flex: 4,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            decoration: BoxDecoration(
              color: const Color(0xff1b2533),
              borderRadius: BorderRadius.circular(18),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _renderedBytes == null
                      ? const Center(
                          child: CircularProgressIndicator(color: _gold),
                        )
                      : InteractiveViewer(
                          maxScale: 4,
                          minScale: 1,
                          child: Center(
                            child: Image.memory(
                              _renderedBytes!,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                ),
                if (_rendering)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _gold,
                            ),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'جارٍ المعالجة...',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _format.label,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 6,
          child: Container(
            margin: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 10,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: DefaultTabController(
              length: 3,
              child: Column(
                children: [
                  const TabBar(
                    labelColor: _navy,
                    unselectedLabelColor: Colors.black45,
                    indicatorColor: _navy,
                    labelStyle: TextStyle(fontWeight: FontWeight.bold),
                    tabs: [
                      Tab(text: 'القالب'),
                      Tab(text: 'الفلاتر'),
                      Tab(text: 'التعديلات'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _templateTab(),
                        _filterTab(),
                        _adjustTab(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _busy ? null : _showImageSourceDialog,
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text(
                      'تغيير الصورة',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'مشاركة',
                  visualDensity: VisualDensity.compact,
                  onPressed: _busy || _rendering || _renderedBytes == null
                      ? null
                      : _shareImage,
                  icon: const Icon(Icons.share_outlined),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _busy || _rendering || _renderedBytes == null
                        ? null
                        : _saveImage,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_alt, size: 19),
                    label: const Text('حفظ في المعرض'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _templateTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      children: [
        const Text(
          'مقاس الصورة',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 2),
        const Text(
          'اختر المقاس المناسب لمنصة النشر',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final format in CatalogFormat.values)
              ChoiceChip(
                label: Text(format.label),
                selected: _format == format,
                onSelected: (_) {
                  if (_format == format) return;
                  setState(() => _format = format);
                  _renderNow();
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _format.hint,
          style: const TextStyle(fontSize: 11, color: _green),
        ),
        const SizedBox(height: 14),
        const Text(
          'لون الخلفية',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final preset in _backgrounds) _backgroundSwatch(preset),
          ],
        ),
        if (_format == CatalogFormat.original)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xfffff5e0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 17, color: Color(0xffa86b00)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'اختر قالباً مربعاً أو عمودياً لتفعيل الخلفية والهوامش.',
                      style: TextStyle(fontSize: 12, color: Color(0xff7a4e00)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        AdjustmentSlider(
          icon: Icons.crop_free,
          label: 'الهامش حول المنتج',
          value: _margin,
          min: 0.0,
          max: 0.25,
          divisions: 10,
          valueLabel: (value) => '${(value * 100).round()}%',
          onChanged: (value) => _updateAdjustment(() => _margin = value),
        ),
      ],
    );
  }

  Widget _backgroundSwatch(_BackgroundPreset preset) {
    final selected = _background == preset.color;
    final color = Color(preset.color);
    final light = color.computeLuminance() > 0.5;
    return Tooltip(
      message: preset.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (selected) return;
          setState(() => _background = preset.color);
          _renderNow();
        },
        child: Container(
          width: 58,
          height: 46,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _green : Colors.black12,
              width: selected ? 3 : 1,
            ),
          ),
          child: selected
              ? Icon(
                  Icons.check,
                  color: light ? _navy : Colors.white,
                  size: 20,
                )
              : null,
        ),
      ),
    );
  }

  Widget _filterTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      children: [
        const Text(
          'فلتر اللون',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 2),
        const Text(
          'اختر فلتراً ثم عدّل الدرجات من تبويب التعديلات.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in ImageFilter.values)
              FilterItem(
                filter: filter,
                isSelected: _filter == filter,
                onTap: () {
                  if (_filter == filter) return;
                  setState(() => _filter = filter);
                  _renderNow();
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _green.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_outlined, color: _green, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _filter.hint,
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _percent(double value) => '${(value * 100).round()}%';

  String _signedPercent(double value) {
    final number = (value * 100).round();
    return number > 0 ? '+$number%' : '$number%';
  }

  Widget _adjustTab() {
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 18),
      children: [
        AdjustmentSlider(
          icon: Icons.brightness_6_outlined,
          label: 'السطوع',
          value: _brightness,
          min: -1.0,
          max: 1.0,
          divisions: 20,
          valueLabel: _signedPercent,
          onChanged: (value) => _updateAdjustment(() => _brightness = value),
        ),
        AdjustmentSlider(
          icon: Icons.contrast,
          label: 'التباين',
          value: _contrast,
          min: 0.0,
          max: 2.0,
          divisions: 20,
          valueLabel: _percent,
          onChanged: (value) => _updateAdjustment(() => _contrast = value),
        ),
        AdjustmentSlider(
          icon: Icons.color_lens_outlined,
          label: 'تشبع اللون',
          value: _saturation,
          min: 0.0,
          max: 2.0,
          divisions: 20,
          valueLabel: _percent,
          onChanged: (value) => _updateAdjustment(() => _saturation = value),
        ),
        AdjustmentSlider(
          icon: Icons.wb_sunny_outlined,
          label: 'حرارة اللون',
          value: _warmth,
          min: -1.0,
          max: 1.0,
          divisions: 20,
          valueLabel: _signedPercent,
          onChanged: (value) => _updateAdjustment(() => _warmth = value),
        ),
        AdjustmentSlider(
          icon: Icons.vignette_outlined,
          label: 'تظليل الحواف',
          value: _vignette,
          min: 0.0,
          max: 1.0,
          divisions: 10,
          valueLabel: _percent,
          onChanged: (value) => _updateAdjustment(() => _vignette = value),
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton.icon(
            onPressed: _busy ? null : _resetAdjustments,
            icon: const Icon(Icons.restart_alt, size: 18),
            label: const Text('إعادة ضبط الفلاتر والتعديلات'),
          ),
        ),
      ],
    );
  }
}
