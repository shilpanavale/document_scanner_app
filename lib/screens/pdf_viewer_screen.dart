import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../utils/pdf_generator.dart';
import '../utils/scanned_image_store.dart';

/// In-app PDF viewer (mobile paths and web data URLs).
class PdfViewerScreen extends StatelessWidget {
  final String pdfPath;
  final String title;

  const PdfViewerScreen({
    super.key,
    required this.pdfPath,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: const Color(0xFF1A73E8),
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<Uint8List>(
        future: ScannedImageStore.readBytes(pdfPath),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return _errorView('Could not load PDF.\n${snapshot.error ?? ''}');
          }
          if (!PdfGenerator.isValidPdfBytes(snapshot.data!)) {
            return _errorView(
              'This file is not a valid PDF.\n'
              'On web, scan again — the app now builds a real PDF from your image.',
            );
          }
          return PdfPreview(
            maxPageWidth: 700,
            allowPrinting: true,
            allowSharing: true,
            canChangePageFormat: false,
            canChangeOrientation: false,
            build: (_) async => snapshot.data!,
          );
        },
      ),
    );
  }

  Widget _errorView(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey[600]),
        ),
      ),
    );
  }
}
