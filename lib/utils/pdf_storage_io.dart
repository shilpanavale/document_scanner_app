import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> savePdfBytes(List<int> bytes, String fileName) async {
  Directory base;
  try {
    base = await getApplicationDocumentsDirectory();
  } catch (_) {
    base = await getTemporaryDirectory();
  }

  final pdfDir = Directory('${base.path}/DocScan');
  if (!pdfDir.existsSync()) {
    await pdfDir.create(recursive: true);
  }

  final filePath = '${pdfDir.path}/$fileName';
  final file = File(filePath);
  await file.writeAsBytes(bytes);
  return filePath;
}
