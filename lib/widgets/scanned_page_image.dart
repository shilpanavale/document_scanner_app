import 'package:flutter/material.dart';

import '../models/scanned_document.dart';
import '../utils/scanned_image_store.dart';
import 'image_from_path.dart';

/// Displays a persisted scan page without throwing if the file is missing.
class ScannedPageImage extends StatelessWidget {
  final ScannedPage page;
  final BoxFit fit;

  const ScannedPageImage({
    super.key,
    required this.page,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (ScannedImageStore.isPdfPath(page.imagePath)) {
      return _pdfPlaceholder();
    }

    if (ScannedImageStore.isNetworkUri(page.imagePath)) {
      return imageFromPath(page.imagePath, fit);
    }

    return FutureBuilder<bool>(
      future: ScannedImageStore.exists(page.imagePath),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        if (snapshot.data != true) {
          return _placeholder();
        }
        return imageFromPath(
          ScannedImageStore.normalizePath(page.imagePath),
          fit,
        );
      },
    );
  }

  Widget _placeholder() {
    return Container(
      color: const Color(0xFFE8EAED),
      alignment: Alignment.center,
      child: const Icon(Icons.image_not_supported_outlined,
          color: Color(0xFF9AA0A6), size: 32),
    );
  }

  Widget _pdfPlaceholder() {
    return Container(
      color: const Color(0xFFE8F0FE),
      alignment: Alignment.center,
      child: const Icon(Icons.picture_as_pdf,
          color: Color(0xFF1A73E8), size: 36),
    );
  }
}
