/// Result of a web scan session (one or more cropped image data URLs).
class WebScanSessionResult {
  final List<String> croppedImages;

  const WebScanSessionResult(this.croppedImages);

  bool get isEmpty => croppedImages.isEmpty;
}
