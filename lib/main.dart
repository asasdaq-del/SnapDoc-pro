import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'services/billing_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SnapDocApp());
}

class SnapDocApp extends StatelessWidget {
  const SnapDocApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SnapDoc Pro',
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: const ScannerHomePage(),
    );
  }
}

class ScannerHomePage extends StatefulWidget {
  const ScannerHomePage({super.key});

  @override
  State<ScannerHomePage> createState() => _ScannerHomePageState();
}

class _ScannerHomePageState extends State<ScannerHomePage> {
  // يكفي لطباعة واضحة على A4 دون استهلاك كبير للذاكرة
  static const double _maxImageSide = 2000;

  final _picker = ImagePicker();
  final _billing = BillingService();

  final List<File> _pages = [];
  bool _isPro = false;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final saved = await _billing.loadSavedProStatus();
    if (mounted) setState(() => _isPro = saved);

    if (!mounted) return;

    // نشترك قبل initialize حتى لا تضيع أي رسالة أو تحديث شراء
    _billing.proStream.listen((unlocked) {
      if (mounted) setState(() => _isPro = unlocked);
    });
    _billing.errorStream.listen((msg) {
      if (!mounted) return;
      _showMessage(msg);
    });

    await _recoverLostImages();
    await _billing.initialize();
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// أندرويد قد يغلق التطبيق أثناء فتح الكاميرا، فنستعيد الصورة هنا
  Future<void> _recoverLostImages() async {
    if (!Platform.isAndroid) return;
    final response = await _picker.retrieveLostData();
    if (response.isEmpty || !mounted) return;
    final files = response.files;
    if (files == null) {
      _showMessage('تعذر استرجاع الصورة، حاول مرة أخرى.');
      return;
    }
    final allowed = _isPro ? files : files.take(2);
    setState(() => _pages.addAll(allowed.map((x) => File(x.path))));
  }

  Future<void> _addFromCamera() async {
    if (!_isPro && _pages.length >= 2) {
      _showPaywall();
      return;
    }
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: _maxImageSide,
      maxHeight: _maxImageSide,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      setState(() => _pages.add(File(picked.path)));
    }
  }

  Future<void> _addFromGallery() async {
    if (!_isPro && _pages.length >= 2) {
      _showPaywall();
      return;
    }
    final picked = await _picker.pickMultiImage(
      maxWidth: _maxImageSide,
      maxHeight: _maxImageSide,
      imageQuality: 85,
    );
    if (picked.isEmpty || !mounted) return;

    for (final x in picked) {
      if (!_isPro && _pages.length >= 2) {
        _showPaywall();
        break;
      }
      _pages.add(File(x.path));
    }
    setState(() {});
  }

  Future<void> _exportPdf() async {
    if (_pages.isEmpty) return;
    setState(() => _isExporting = true);

    try {
      final doc = pw.Document();
      for (final file in _pages) {
        final bytes = await file.readAsBytes();
        final image = pw.MemoryImage(bytes);
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(16),
            build: (ctx) => pw.Center(
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
        );
      }

      await Printing.sharePdf(
        bytes: await doc.save(),
        filename: 'SnapDoc_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
    } catch (e) {
      debugPrint('PDF export failed: $e');
      if (mounted) _showMessage('فشل تصدير ملف PDF، حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showPaywall() {
    final price = _billing.proProduct?.price;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'افتح SnapDoc Pro مدى الحياة',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'النسخة المجانية تتيح صفحتين لكل ملف. الترقية لمرة واحدة تفتح لك صفحات غير محدودة، عمل كامل أوفلاين، وبدون أي اشتراكات أو إعلانات.',
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                await _billing.buyPro();
              },
              icon: const Icon(Icons.lock_open),
              label: Text(
                price == null ? 'شراء لمرة واحدة' : 'شراء لمرة واحدة ($price)',
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _billing.restore();
              },
              child: const Text('استعادة المشتريات السابقة'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _billing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SnapDoc Pro'),
        actions: [
          TextButton.icon(
            onPressed: _isPro ? null : _showPaywall,
            icon: Icon(_isPro ? Icons.verified : Icons.workspace_premium),
            label: Text(_isPro ? 'Pro' : 'ترقية'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _addFromCamera,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('تصوير مستند'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _addFromGallery,
                    icon: const Icon(Icons.photo_library),
                    label: const Text('من المعرض'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _pages.isEmpty
                ? const Center(
                    child: Text('ابدأ بتصوير مستند أو اختيار صور من المعرض'),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: _pages.length,
                    itemBuilder: (context, i) => Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(_pages[i], fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 6,
                          left: 6,
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              iconSize: 18,
                              color: Colors.white,
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() => _pages.removeAt(i)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          if (_pages.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _isExporting ? null : _exportPdf,
                    icon: _isExporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.picture_as_pdf),
                    label: Text(
                      _isExporting ? 'جاري التصدير...' : 'تصدير PDF (${_pages.length} صفحة)',
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
