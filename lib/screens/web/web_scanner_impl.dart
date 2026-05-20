import 'package:flutter/material.dart';

import 'web_document_scanner_page.dart';
import 'web_scan_session_result.dart';

Future<WebScanSessionResult?> openWebScanner(
  BuildContext context, {
  int existingPageCount = 0,
}) {
  return Navigator.push<WebScanSessionResult>(
    context,
    MaterialPageRoute(
      builder: (_) => WebDocumentScannerPage(
        existingPageCount: existingPageCount,
      ),
    ),
  );
}
