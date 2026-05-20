import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

/// Web: stores scans as stable data URLs (blob URLs expire after navigation).
class ScannedImageStore {
  static const _persistTimeout = Duration(seconds: 15);

  static Future<Never> pagesDirectory() async {
    throw UnsupportedError('pagesDirectory is not used on web');
  }

  static Future<Never> pdfDirectory() async {
    throw UnsupportedError('pdfDirectory is not used on web');
  }

  static String normalizePath(String uriOrPath) => uriOrPath.trim();

  static bool isPdfPath(String path) {
    final lower = path.toLowerCase();
    if (lower.startsWith('data:image')) return false;
    return lower.startsWith('data:application/pdf') || lower.endsWith('.pdf');
  }

  static bool isNetworkUri(String path) =>
      path.startsWith('data:') || path.startsWith('blob:');

  static Future<bool> exists(String path) async {
    if (path.startsWith('data:')) return true;
    if (path.startsWith('blob:')) {
      try {
        await _readBlobUrl(path);
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  static Future<bool> isInPagesDirectory(String path) async =>
      path.startsWith('data:image');

  static Future<Uint8List> readBytes(String path) async {
    final normalized = normalizePath(path);
    if (normalized.startsWith('data:')) {
      return _decodeDataUrl(normalized);
    }
    if (normalized.startsWith('blob:')) {
      return _readBlobUrl(normalized);
    }
    throw Exception('Cannot read path on web: $normalized');
  }

  static Uint8List _decodeDataUrl(String dataUrl) {
    final comma = dataUrl.indexOf(',');
    if (comma < 0) {
      throw FormatException('Invalid data URL');
    }
    return base64Decode(dataUrl.substring(comma + 1));
  }

  static Future<Uint8List> _readBlobUrl(String blobUrl) async {
    final request = await html.HttpRequest.request(
      blobUrl,
      responseType: 'arraybuffer',
    );
    final buffer = request.response;
    if (buffer is! ByteBuffer) {
      throw Exception('Failed to read blob URL');
    }
    return Uint8List.view(buffer);
  }

  static Future<String> persistPdf(String pdfUri) async {
    return _persistPdf(pdfUri).timeout(
      _persistTimeout,
      onTimeout: () => throw TimeoutException(
        'Saving PDF took too long. Please scan again.',
        _persistTimeout,
      ),
    );
  }

  static Future<String> _persistPdf(String pdfUri) async {
    return _toDataUrl(await readBytes(pdfUri), 'application/pdf');
  }

  static Future<String> persist(String uriOrPath) async {
    final results = await persistAll([uriOrPath]);
    return results.first;
  }

  static Future<List<String>> persistAll(Iterable<String> uriOrPaths) async {
    final sources =
        uriOrPaths.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (sources.isEmpty) return [];

    return Future.wait(sources.map(_persistOne)).timeout(
      _persistTimeout,
      onTimeout: () => throw TimeoutException(
        'Saving scanned pages took too long. Please scan again.',
        _persistTimeout,
      ),
    );
  }

  static Future<String> _persistOne(String uriOrPath) async {
    if (uriOrPath.startsWith('data:image')) {
      return uriOrPath;
    }
    if (uriOrPath.startsWith('data:application/pdf')) {
      return uriOrPath;
    }
    final bytes = await readBytes(uriOrPath);
    final mime = isPdfPath(uriOrPath) ? 'application/pdf' : 'image/jpeg';
    return _toDataUrl(bytes, mime);
  }

  static String _toDataUrl(Uint8List bytes, String mime) {
    return 'data:$mime;base64,${base64Encode(bytes)}';
  }
}
