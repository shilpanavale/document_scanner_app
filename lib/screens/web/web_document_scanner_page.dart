// ignore: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:html' as html;

import 'package:flutter/material.dart';

import 'web_scan_session_result.dart';

/// Web document scanner with multi-page "Keep Scanning" support.
class WebDocumentScannerPage extends StatefulWidget {
  final int existingPageCount;

  const WebDocumentScannerPage({
    super.key,
    this.existingPageCount = 0,
  });

  @override
  State<WebDocumentScannerPage> createState() => _WebDocumentScannerPageState();
}

class _WebDocumentScannerPageState extends State<WebDocumentScannerPage> {
  String? _imageUrl;
  final List<String> _sessionPages = [];

  /// Crop rect in displayed-image coordinates (see [_buildCropView]).
  double _top = 0;
  double _left = 0;
  double _cropWidth = 200;
  double _cropHeight = 200;

  double _naturalW = 0;
  double _naturalH = 0;
  double _displayW = 0;
  double _displayH = 0;

  int get _totalPages => widget.existingPageCount + _sessionPages.length;

  void _captureImage() {
    final input = html.FileUploadInputElement()..accept = 'image/*';
    input.click();

    input.onChange.listen((_) {
      final files = input.files;
      if (files == null || files.isEmpty) return;

      final reader = html.FileReader();
      reader.readAsDataUrl(files[0]);
      reader.onLoadEnd.listen((_) {
        final url = reader.result as String?;
        if (url == null) return;
        _loadImageMeta(url);
      });
    });
  }

  void _loadImageMeta(String url) {
    final img = html.ImageElement(src: url);
    img.onLoad.listen((_) {
      if (!mounted) return;
      setState(() {
        _imageUrl = url;
        _naturalW = img.naturalWidth.toDouble();
        _naturalH = img.naturalHeight.toDouble();
      });
    });
  }

  void _initDisplayCrop(double displayW, double displayH) {
    if (_displayW == displayW && _displayH == displayH) return;
    _displayW = displayW;
    _displayH = displayH;
    setState(() {
      _left = 0;
      _top = 0;
      _cropWidth = displayW;
      _cropHeight = displayH;
    });
  }

  Future<String?> _cropCurrentImage() async {
    if (_imageUrl == null || _naturalW <= 0 || _displayW <= 0) return null;

    final scaleX = _naturalW / _displayW;
    final scaleY = _naturalH / _displayH;

    final srcLeft = (_left * scaleX).clamp(0, _naturalW);
    final srcTop = (_top * scaleY).clamp(0, _naturalH);
    final srcW = (_cropWidth * scaleX).clamp(1, _naturalW - srcLeft);
    final srcH = (_cropHeight * scaleY).clamp(1, _naturalH - srcTop);

    final completer = Completer<String?>();
    final img = html.ImageElement(src: _imageUrl!);
    img.onLoad.listen((_) {
      final canvas = html.CanvasElement(
        width: srcW.round(),
        height: srcH.round(),
      );
      final ctx = canvas.context2D;
      ctx.drawImageScaledFromSource(
        img,
        srcLeft,
        srcTop,
        srcW,
        srcH,
        0,
        0,
        srcW,
        srcH,
      );
      completer.complete(canvas.toDataUrl('image/jpeg', 0.92));
    });
    img.onError.listen((_) {
      if (!completer.isCompleted) completer.complete(null);
    });
    return completer.future;
  }

  Future<void> _keepScanning() async {
    final cropped = await _cropCurrentImage();
    if (!mounted || cropped == null) return;

    setState(() {
      _sessionPages.add(cropped);
      _imageUrl = null;
      _displayW = 0;
      _displayH = 0;
    });
    _captureImage();
  }

  Future<void> _finishScanning() async {
    if (_imageUrl == null) {
      if (_sessionPages.isEmpty) {
        Navigator.pop(context);
        return;
      }
      Navigator.pop(context, WebScanSessionResult(_sessionPages));
      return;
    }

    final cropped = await _cropCurrentImage();
    if (!mounted || cropped == null) return;

    Navigator.pop(
      context,
      WebScanSessionResult([..._sessionPages, cropped]),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _captureImage());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Document'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_totalPages > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Chip(
                  label: Text(
                    '$_totalPages page${_totalPages > 1 ? 's' : ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: _imageUrl == null
                    ? _buildEmptyPicker()
                    : _buildCropView(),
              ),
            ),
          ),
          if (_imageUrl != null) _buildActions(),
        ],
      ),
    );
  }

  Widget _buildEmptyPicker() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.add_photo_alternate_outlined,
            size: 64, color: Color(0xFF1A73E8)),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _captureImage,
          icon: const Icon(Icons.upload_file),
          label: const Text('Select Photo'),
        ),
        if (_sessionPages.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '${_sessionPages.length} page(s) in this session',
            style: TextStyle(color: Colors.grey[600]),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              context,
              WebScanSessionResult(_sessionPages),
            ),
            child: const Text('Finish without new photo'),
          ),
        ],
      ],
    );
  }

  Widget _buildCropView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final aspect = _naturalH > 0 ? _naturalW / _naturalH : 1.0;
        final displayW = maxW;
        final displayH = maxW / aspect;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_imageUrl != null) {
            _initDisplayCrop(displayW, displayH);
          }
        });

        return SizedBox(
          width: displayW,
          height: displayH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Image.network(_imageUrl!, width: displayW, height: displayH, fit: BoxFit.fill),
              Positioned(
                top: _top,
                left: _left,
                child: GestureDetector(
                  onPanUpdate: (d) {
                    setState(() {
                      _left = (_left + d.delta.dx).clamp(0, displayW - 40);
                      _top = (_top + d.delta.dy).clamp(0, displayH - 40);
                    });
                  },
                  child: Container(
                    width: _cropWidth.clamp(40, displayW),
                    height: _cropHeight.clamp(40, displayH),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF1A73E8), width: 2),
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _handle(-1, -1, (dx, dy) {
                          _cropWidth -= dx;
                          _cropHeight -= dy;
                          _left += dx;
                          _top += dy;
                        }),
                        _handle(1, -1, (dx, dy) {
                          _cropWidth += dx;
                          _cropHeight -= dy;
                          _top += dy;
                        }),
                        _handle(-1, 1, (dx, dy) {
                          _cropWidth -= dx;
                          _cropHeight += dy;
                          _left += dx;
                        }),
                        _handle(1, 1, (dx, dy) {
                          _cropWidth += dx;
                          _cropHeight += dy;
                        }),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _handle(
    int xSign,
    int ySign,
    void Function(double dx, double dy) onDrag,
  ) {
    return Positioned(
      top: ySign < 0 ? -10 : null,
      bottom: ySign > 0 ? -10 : null,
      left: xSign < 0 ? -10 : null,
      right: xSign > 0 ? -10 : null,
      child: GestureDetector(
        onPanUpdate: (d) => setState(() => onDrag(d.delta.dx, d.delta.dy)),
        child: Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: Color(0xFF1A73E8),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _buildActions() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Keep Scanning = add page & pick next photo • Done = finish',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _keepScanning,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 20),
                    label: const Text('Keep Scanning'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _finishScanning,
                    icon: const Icon(Icons.check, size: 20),
                    label: const Text('Done'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1A73E8),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
