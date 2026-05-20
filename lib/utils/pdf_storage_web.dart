import 'dart:convert';

Future<String> savePdfBytes(List<int> bytes, String fileName) async {
  return 'data:application/pdf;base64,${base64Encode(bytes)}';
}
