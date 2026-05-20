import 'package:flutter/material.dart';

import 'web_scan_session_result.dart';

Future<WebScanSessionResult?> openWebScanner(
  BuildContext context, {
  int existingPageCount = 0,
}) async {
  throw UnsupportedError('Web scanner is only available on web');
}
