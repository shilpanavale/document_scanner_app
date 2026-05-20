import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../models/scanned_document.dart';
import '../utils/pdf_generator.dart';
import '../utils/scanned_image_store.dart';
import '../widgets/scanned_page_image.dart';
import 'pdf_viewer_screen.dart';

class DocumentViewerScreen extends StatefulWidget {
  final ScannedDocument document;

  const DocumentViewerScreen({super.key, required this.document});

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  int _currentPage = 0;
  final PageController _pageController = PageController();
  bool _isGenerating = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openPdf() async {
    setState(() => _isGenerating = true);
    try {
      final pdfPath = await _ensurePdfPath();
      if (!mounted) return;
      setState(() => _isGenerating = false);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfViewerScreen(
            pdfPath: pdfPath,
            title: widget.document.name,
          ),
        ),
      );
    } catch (e) {
      setState(() => _isGenerating = false);
      _showError('Failed to open PDF: $e');
    }
  }

  Future<String> _ensurePdfPath() async {
    var path = widget.document.savedPdfPath;
    if (path != null && await ScannedImageStore.exists(path)) {
      final bytes = await ScannedImageStore.readBytes(path);
      if (PdfGenerator.isValidPdfBytes(bytes)) {
        return path;
      }
    }
    path = await PdfGenerator.generatePdf(
      pages: widget.document.pages,
      name: widget.document.name,
    );
    widget.document.savedPdfPath = path;
    return path;
  }

  Future<void> _openPdfExternally() async {
    if (kIsWeb) {
      await _openPdf();
      return;
    }
    setState(() => _isGenerating = true);
    try {
      final pdfPath = await _ensurePdfPath();
      setState(() => _isGenerating = false);
      await OpenFilex.open(pdfPath);
    } catch (e) {
      setState(() => _isGenerating = false);
      _showError('Failed to open PDF: $e');
    }
  }

  Future<void> _sharePdf() async {
    setState(() => _isGenerating = true);
    try {
      final pdfPath = await _ensurePdfPath();
      setState(() => _isGenerating = false);
      await Share.shareXFiles(
        [XFile(pdfPath)],
        subject: widget.document.name,
      );
    } catch (e) {
      setState(() => _isGenerating = false);
      _showError('Failed to share: $e');
    }
  }

  bool get _isPdfDocument =>
      widget.document.savedPdfPath != null &&
      widget.document.pages.isNotEmpty &&
      ScannedImageStore.isPdfPath(widget.document.pages.first.imagePath);

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              doc.name,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Page ${_currentPage + 1} of ${doc.pageCount}',
              style: const TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ],
        ),
        actions: [
          if (_isGenerating)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
            )
          else ...[
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              tooltip: 'Open PDF',
              onPressed: _openPdf,
            ),
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Share',
              onPressed: _sharePdf,
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isPdfDocument
                ? _buildPdfPrompt(doc)
                : PageView.builder(
                    controller: _pageController,
                    itemCount: doc.pages.length,
                    onPageChanged: (index) =>
                        setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.all(8),
                        child: _buildPageView(doc.pages[index], index),
                      );
                    },
                  ),
          ),
          _buildBottomBar(doc),
        ],
      ),
    );
  }

  Widget _buildPdfPrompt(ScannedDocument doc) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.picture_as_pdf,
                size: 72, color: Color(0xFF1A73E8)),
            const SizedBox(height: 20),
            Text(
              '${doc.pageCount} page${doc.pageCount > 1 ? 's' : ''} scanned as PDF',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _openPdf,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('View PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A73E8),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _openPdfExternally,
              child: const Text('Open in another app',
                  style: TextStyle(color: Colors.white70)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageView(ScannedPage page, int index) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 6.0,
          child: ScannedPageImage(page: page, fit: BoxFit.contain),
        ),
      ),
    );
  }

  Widget _buildBottomBar(ScannedDocument doc) {
    return Container(
      color: const Color(0xFF111111),
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Page dots
          if (doc.pageCount > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                doc.pageCount,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _currentPage ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _currentPage
                        ? const Color(0xFF1A73E8)
                        : Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),

          if (doc.pageCount > 1) const SizedBox(height: 12),

          // Thumbnail strip
          SizedBox(
            height: 68,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: doc.pageCount,
              itemBuilder: (context, index) {
                final isActive = index == _currentPage;
                return GestureDetector(
                  onTap: () {
                    _pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOut,
                    );
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 8),
                    width: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isActive
                            ? const Color(0xFF1A73E8)
                            : Colors.transparent,
                        width: 2,
                      ),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: const Color(0xFF1A73E8).withOpacity(0.4),
                                blurRadius: 8,
                              )
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: ScannedPageImage(
                        page: doc.pages[index],
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: _BottomActionButton(
                  icon: Icons.picture_as_pdf_outlined,
                  label: 'Open PDF',
                  color: const Color(0xFF1A73E8),
                  onTap: _openPdf,
                  isLoading: _isGenerating,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BottomActionButton(
                  icon: Icons.share_outlined,
                  label: 'Share PDF',
                  color: const Color(0xFF2ECC71),
                  onTap: _sharePdf,
                  isLoading: _isGenerating,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool isLoading;

  const _BottomActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: color,
                    strokeWidth: 2,
                  ),
                )
              else
                Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
