import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/scanned_document.dart';
import 'pdf_storage.dart';
import 'scanned_image_store.dart';

class PdfGenerator {
  static bool isValidPdfBytes(Uint8List bytes) {
    return bytes.length >= 4 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46; // %PDF
  }

  /// Page size in PDF points matching the image aspect ratio (no extra crop).
  static PdfPageFormat _pageFormatForPixels(int pixelWidth, int pixelHeight) {
    const maxEdge = 1440.0;
    var w = pixelWidth.toDouble();
    var h = pixelHeight.toDouble();
    if (w <= 0 || h <= 0) return PdfPageFormat.a4;

    if (w > maxEdge || h > maxEdge) {
      final scale = maxEdge / (w > h ? w : h);
      w *= scale;
      h *= scale;
    }
    return PdfPageFormat(
      w,
      h,
      marginAll: 0,
      marginLeft: 0,
      marginRight: 0,
      marginTop: 0,
      marginBottom: 0,
    );
  }

  static Future<String> generatePdf({
    required List<ScannedPage> pages,
    required String name,
  }) async {
    if (pages.isEmpty) throw Exception('No pages to save.');

    final pdf = pw.Document(title: name, author: 'DocScan');
    var addedPages = 0;

    for (final page in pages) {
      if (ScannedImageStore.isPdfPath(page.imagePath)) {
        continue;
      }
      final imagePath = ScannedImageStore.normalizePath(
        await ScannedImageStore.isInPagesDirectory(page.imagePath)
            ? page.imagePath
            : await ScannedImageStore.persist(page.imagePath),
      );
      final imageBytes = await ScannedImageStore.readBytes(imagePath);

      final decoded = img.decodeImage(imageBytes);
      if (decoded == null) {
        throw Exception('Could not decode image for PDF: $imagePath');
      }

      final pageFormat = _pageFormatForPixels(decoded.width, decoded.height);
      final pageW = pageFormat.width;
      final pageH = pageFormat.height;
      final image = pw.MemoryImage(imageBytes);

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (pw.Context ctx) {
            return pw.SizedBox(
              width: pageW,
              height: pageH,
              child: pw.Image(
                image,
                width: pageW,
                height: pageH,
                fit: pw.BoxFit.fill,
              ),
            );
          },
        ),
      );
      addedPages++;
    }

    if (addedPages == 0) {
      throw Exception('No image pages to build PDF from.');
    }

    final sanitized =
        name.replaceAll(RegExp(r'[^\w\s\-]'), '').trim().replaceAll(' ', '_');
    final fileName =
        '${sanitized.isEmpty ? 'scan' : sanitized}_${DateTime.now().millisecondsSinceEpoch}.pdf';

    return savePdfBytes(await pdf.save(), fileName);
  }
}
