import 'package:uuid/uuid.dart';

import '../utils/scanned_image_store.dart';

class ScannedDocument {
  final String id;
  String name;
  final List<ScannedPage> pages;
  final DateTime createdAt;
  DateTime updatedAt;
  String? savedPdfPath;

  ScannedDocument({
    String? id,
    required this.name,
    List<ScannedPage>? pages,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.savedPdfPath,
  })  : id = id ?? const Uuid().v4(),
        pages = pages ?? [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  int get pageCount => pages.length;

  void addPage(ScannedPage page) {
    pages.add(page);
    updatedAt = DateTime.now();
  }

  void removePage(int index) {
    if (index >= 0 && index < pages.length) {
      pages.removeAt(index);
      updatedAt = DateTime.now();
    }
  }

  void reorderPages(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final page = pages.removeAt(oldIndex);
    pages.insert(newIndex, page);
    updatedAt = DateTime.now();
  }
}

class ScannedPage {
  final String id;
  final String imagePath;
  final DateTime capturedAt;

  ScannedPage({
    String? id,
    required this.imagePath,
    DateTime? capturedAt,
  })  : id = id ?? const Uuid().v4(),
        capturedAt = capturedAt ?? DateTime.now();

  bool get isDisplayableUri =>
      ScannedImageStore.isNetworkUri(imagePath) ||
      ScannedImageStore.isPdfPath(imagePath);
}
