import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_doc_scanner/flutter_doc_scanner.dart';
import '../models/scanned_document.dart';
import '../utils/pdf_generator.dart';
import '../utils/scanned_image_store.dart';
import '../widgets/scanned_page_image.dart';
import 'pdf_viewer_screen.dart';
import 'web/web_scanner.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with TickerProviderStateMixin {
  final FlutterDocScanner _scanner = FlutterDocScanner();
  final List<ScannedPage> _pages = [];
  bool _isProcessing = false;
  String _loadingMessage = 'Preparing…';
  /// Android ML Kit PDF path (already persisted after scan).
  String? _scannedPdfPath;
  int _pdfPageCount = 0;

  late AnimationController _slideController;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
    _slideController.forward();
  }

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  /// Launch scanner: web UI, PDF on Android, images on iOS/desktop.
  Future<void> _launchScanner() async {
    if (!mounted) return;
    if (kIsWeb) {
      await _launchWebScanner();
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      await _launchPdfScanner();
    } else {
      await _launchImageScanner();
    }
  }

  /// Custom web scanner with Keep Scanning + multi-page PDF.
  Future<void> _launchWebScanner() async {
    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Opening scanner…';
    });

    try {
      setState(() => _isProcessing = false);

      final session = await openWebScanner(
        context,
        existingPageCount: _pages.length,
      );

      if (!mounted) return;

      if (session == null || session.isEmpty) {
        if (_pages.isEmpty && _scannedPdfPath == null) {
          Navigator.pop(context);
        }
        return;
      }

      setState(() {
        _isProcessing = true;
        _loadingMessage = 'Creating PDF…';
      });

      final paths = await ScannedImageStore.persistAll(session.croppedImages);
      final newPages =
          paths.map((path) => ScannedPage(imagePath: path)).toList();
      final allPages = [..._pages, ...newPages];

      final pdfPath = await PdfGenerator.generatePdf(
        pages: allPages,
        name: 'Scan ${_formatDate(DateTime.now())}',
      );

      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _scannedPdfPath = pdfPath;
        _pdfPageCount = allPages.length;
        _pages
          ..clear()
          ..addAll(allPages);
      });
      _showPagesAddedFeedback(newPages.length);
    } on TimeoutException catch (e) {
      _finishWithError(e.message ?? 'Saving timed out. Please scan again.');
    } catch (e) {
      _finishWithError('Could not save scan: $e');
    }
  }

  Future<void> _launchPdfScanner() async {
    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Opening scanner…';
    });

    try {
      final result = await _scanner.getScannedDocumentAsPdf(page: 20);

      if (!mounted) return;

      if (result == null) {
        setState(() => _isProcessing = false);
        if (_pages.isEmpty && _scannedPdfPath == null) Navigator.pop(context);
        return;
      }

      if (mounted) {
        setState(() => _loadingMessage = 'Saving PDF…');
      }
      final pdfPath = await ScannedImageStore.persistPdf(result.pdfUri);
      final pageCount = result.pageCount > 0 ? result.pageCount : 1;

      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _scannedPdfPath = pdfPath;
        _pdfPageCount = pageCount;
        _pages.clear();
        for (var i = 0; i < pageCount; i++) {
          _pages.add(ScannedPage(imagePath: pdfPath));
        }
      });
      _showPagesAddedFeedback(pageCount);
    } on DocScanException catch (e) {
      _finishWithError('Scan failed [${e.code}]: ${e.message}');
    } on TimeoutException catch (e) {
      _finishWithError(e.message ?? 'Saving timed out. Please scan again.');
    } catch (e) {
      _finishWithError('Could not save scan: $e');
    }
  }

  Future<void> _launchImageScanner() async {
    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Opening scanner…';
    });

    try {
      final result = await _scanner.getScannedDocumentAsImages(
        page: 20,
        imageFormat: ImageFormat.jpeg,
        quality: 0.92,
      );

      if (!mounted) return;

      if (result == null) {
        setState(() => _isProcessing = false);
        if (_pages.isEmpty) Navigator.pop(context);
        return;
      }

      if (result.images.isEmpty) {
        setState(() => _isProcessing = false);
        _showError('No pages were returned from the scanner.');
        return;
      }

      if (mounted) {
        setState(() => _loadingMessage = 'Saving pages…');
      }
      final persistedPaths =
          await ScannedImageStore.persistAll(result.images);
      final newPages = persistedPaths
          .map((path) => ScannedPage(imagePath: path))
          .toList();

      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _scannedPdfPath = null;
        _pages.addAll(newPages);
      });
      _showPagesAddedFeedback(newPages.length);
    } on DocScanException catch (e) {
      _finishWithError('Scan failed [${e.code}]: ${e.message}');
    } on TimeoutException catch (e) {
      _finishWithError(e.message ?? 'Saving timed out. Please scan again.');
    } catch (e) {
      _finishWithError('Could not save scan: $e');
    }
  }

  void _previewPdf() {
    final path = _scannedPdfPath;
    if (path == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          pdfPath: path,
          title: 'Scanned document',
        ),
      ),
    );
  }

  void _finishWithError(String message) {
    if (!mounted) return;
    setState(() => _isProcessing = false);
    _showError(message);
    if (_pages.isEmpty) Navigator.pop(context);
  }

  void _showPagesAddedFeedback(int count) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              '$count page${count > 1 ? 's' : ''} added  •  Total: ${_pages.length}',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1A73E8),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _saveDocument() async {
    if (_pages.isEmpty) return;

    final nameController = TextEditingController(
        text: 'Scan ${_formatDate(DateTime.now())}');

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Save Document',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_pages.length} page${_pages.length > 1 ? 's' : ''} ready to save',
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Document Name',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF1A73E8), width: 2),
                ),
                prefixIcon: const Icon(Icons.edit_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('Save'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1A73E8),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final name = nameController.text.trim();
    setState(() {
      _isProcessing = true;
      _loadingMessage = 'Saving document…';
    });

    try {
      final String pdfPath;
      if (_scannedPdfPath != null) {
        pdfPath = _scannedPdfPath!;
      } else {
        pdfPath = await PdfGenerator.generatePdf(
          pages: _pages,
          name: name,
        );
      }

      final document = ScannedDocument(
        name: name,
        pages: List.from(_pages),
        savedPdfPath: pdfPath,
      );
      if (!mounted) return;
      setState(() => _isProcessing = false);
      Navigator.pop(context, document);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showError('Failed to save: $e');
    }
  }

  void _removePage(int index) => setState(() => _pages.removeAt(index));

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}-${dt.month}-${dt.year}';

  Future<void> _showDiscardDialog() async {
    if (_pages.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Discard Scan?',
            style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'You have ${_pages.length} scanned page${_pages.length > 1 ? 's' : ''} that will be lost.',
          style: TextStyle(color: Colors.grey[600]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Scanning'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) Navigator.pop(context);
  }

  // ─── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Column(
          children: [
            const Text('Scan Document'),
            if (_pages.isNotEmpty)
              Text(
                '${_pages.length} page${_pages.length > 1 ? 's' : ''} scanned',
                style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1A73E8),
                    fontWeight: FontWeight.w500),
              ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: _showDiscardDialog,
        ),
        actions: [
          if (_scannedPdfPath != null)
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'View PDF',
              onPressed: _previewPdf,
            ),
          if (_pages.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: _saveDocument,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: const Text('Save'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1A73E8),
                  textStyle: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFEEEEEE)),
        ),
      ),
      body: _isProcessing
          ? _buildLoader()
          : SlideTransition(
              position: _slideAnimation,
              child: Column(
                children: [
                  Expanded(
                    child: _pages.isEmpty
                        ? _buildEmptyState()
                        : kIsWeb
                            ? _buildPageGrid()
                            : _scannedPdfPath != null
                                ? _buildPdfResult()
                                : _buildPageGrid(),
                  ),
                  _buildBottomBar(),
                ],
              ),
            ),
    );
  }

  Widget _buildLoader() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFF1A73E8)),
          const SizedBox(height: 16),
          Text(_loadingMessage, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: const Color(0xFF1A73E8).withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.document_scanner_outlined,
                size: 48, color: Color(0xFF1A73E8)),
          ),
          const SizedBox(height: 20),
          const Text(
            'Ready to Scan',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1A1A2E)),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap "Scan" to open the document scanner',
            style: TextStyle(color: Colors.grey[500], fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfResult() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: const Color(0xFF1A73E8).withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.picture_as_pdf,
                  size: 48, color: Color(0xFF1A73E8)),
            ),
            const SizedBox(height: 20),
            Text(
              'PDF ready — $_pdfPageCount page${_pdfPageCount > 1 ? 's' : ''}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1A1A2E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap View PDF to preview, then Save to add to your library.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _previewPdf,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('View PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A73E8),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            children: [
              const Text(
                'Scanned Pages',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A2E)),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A73E8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${_pages.length}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              Text('Tap ✕ to remove',
                  style: TextStyle(fontSize: 12, color: Colors.grey[400])),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 3 / 4,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: _pages.length,
            itemBuilder: (context, index) => _PageThumbnail(
              page: _pages[index],
              pageNumber: index + 1,
              onDelete: () => _removePage(index),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).padding.bottom + 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Color(0x15000000), blurRadius: 20, offset: Offset(0, -4))
        ],
      ),
      child: Row(
        children: [
          // Add More Pages button
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _launchScanner,
              icon: const Icon(Icons.document_scanner_outlined, size: 20),
              label: Text(
                _pages.isEmpty ? 'Scan Document' : 'Add More Pages',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A73E8),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          if (_scannedPdfPath != null) ...[
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _previewPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                label: const Text('View PDF'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1A73E8),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
          if (_pages.isNotEmpty) ...[
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _saveDocument,
                icon: const Icon(Icons.save, size: 20),
                label: const Text('Save',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2ECC71),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Page Thumbnail ─────────────────────────────────────────────────────────

class _PageThumbnail extends StatelessWidget {
  final ScannedPage page;
  final int pageNumber;
  final VoidCallback onDelete;

  const _PageThumbnail({
    required this.page,
    required this.pageNumber,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 6,
                  offset: const Offset(0, 2))
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: ScannedPageImage(page: page),
          ),
        ),
        Positioned(
          bottom: 6,
          left: 6,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text('P$pageNumber',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700)),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onDelete,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.2), blurRadius: 4)
                ],
              ),
              child:
                  const Icon(Icons.close, color: Colors.white, size: 14),
            ),
          ),
        ),
      ],
    );
  }
}
