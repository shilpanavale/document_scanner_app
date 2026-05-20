import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Mobile/desktop: persists scan files under app documents.
class ScannedImageStore {
  static const _persistTimeout = Duration(seconds: 15);

  static Directory? _pagesDir;
  static Directory? _pdfDir;

  static Future<Directory> pagesDirectory() async {
    if (_pagesDir != null && await _pagesDir!.exists()) {
      return _pagesDir!;
    }
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/DocScan/pages');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _pagesDir = dir;
    return dir;
  }

  static Future<Directory> pdfDirectory() async {
    if (_pdfDir != null && await _pdfDir!.exists()) {
      return _pdfDir!;
    }
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/DocScan/pdfs');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _pdfDir = dir;
    return dir;
  }

  static String normalizePath(String uriOrPath) {
    final trimmed = uriOrPath.trim();
    if (trimmed.startsWith('file://')) {
      return Uri.parse(trimmed).toFilePath();
    }
    return trimmed;
  }

  static bool isPdfPath(String path) =>
      normalizePath(path).toLowerCase().endsWith('.pdf');

  static bool isNetworkUri(String path) =>
      path.startsWith('data:') || path.startsWith('blob:');

  static Future<bool> exists(String path) async {
    if (isNetworkUri(path)) return true;
    return File(normalizePath(path)).exists();
  }

  static Future<bool> isInPagesDirectory(String path) async {
    final dir = await pagesDirectory();
    return normalizePath(path).startsWith(dir.path);
  }

  static Future<Uint8List> readBytes(String path) async {
    final normalized = normalizePath(path);
    final file = File(normalized);
    if (!await file.exists()) {
      throw PathNotFoundException(
        normalized,
        const OSError('No such file or directory', 2),
      );
    }
    return file.readAsBytes();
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
    final dir = await pdfDirectory();
    final dest = File('${dir.path}/${const Uuid().v4()}.pdf');

    if (pdfUri.startsWith('file://') || !pdfUri.contains('://')) {
      final src = File(normalizePath(pdfUri));
      if (src.existsSync()) {
        src.copySync(dest.path);
        return dest.path;
      }
    }

    final bytes = await XFile(pdfUri).readAsBytes();
    await dest.writeAsBytes(bytes, flush: true);
    return dest.path;
  }

  static Future<String> persist(String uriOrPath) async {
    final results = await persistAll([uriOrPath]);
    return results.first;
  }

  static Future<List<String>> persistAll(Iterable<String> uriOrPaths) async {
    final sources =
        uriOrPaths.map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (sources.isEmpty) return [];

    return _persistAll(sources).timeout(
      _persistTimeout,
      onTimeout: () => throw TimeoutException(
        'Saving scanned pages took too long. Please scan again.',
        _persistTimeout,
      ),
    );
  }

  static Future<List<String>> _persistAll(List<String> sources) async {
    final dir = await pagesDirectory();

    if (sources.every((p) => normalizePath(p).startsWith(dir.path))) {
      for (final p in sources) {
        if (!await File(normalizePath(p)).exists()) {
          throw PathNotFoundException(
            p,
            const OSError('No such file or directory', 2),
          );
        }
      }
      return sources.map(normalizePath).toList();
    }

    final out = <String>[];
    for (final uriOrPath in sources) {
      out.add(await _persistOne(uriOrPath, dir));
    }
    return out;
  }

  static Future<String> _persistOne(String uriOrPath, Directory dir) async {
    final normalized = normalizePath(uriOrPath);

    if (normalized.startsWith(dir.path) && await File(normalized).exists()) {
      return normalized;
    }

    final ext = _extensionFromPath(uriOrPath);
    final dest = File('${dir.path}/${const Uuid().v4()}$ext');

    if (uriOrPath.startsWith('file://') || !uriOrPath.contains('://')) {
      final src = File(normalized);
      if (src.existsSync()) {
        src.copySync(dest.path);
        return dest.path;
      }
    }

    final bytes = await XFile(uriOrPath).readAsBytes();
    await dest.writeAsBytes(bytes, flush: true);
    return dest.path;
  }

  static String _extensionFromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png') || lower.contains('.png')) return '.png';
    return '.jpg';
  }
}
