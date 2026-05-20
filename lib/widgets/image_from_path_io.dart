import 'dart:io';

import 'package:flutter/material.dart';

Widget imageFromPath(String path, BoxFit fit) {
  return Image.file(
    File(path),
    fit: fit,
    width: double.infinity,
    height: double.infinity,
    errorBuilder: (_, __, ___) => const _BrokenImage(),
  );
}

class _BrokenImage extends StatelessWidget {
  const _BrokenImage();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFE8EAED),
      alignment: Alignment.center,
      child: const Icon(Icons.image_not_supported_outlined,
          color: Color(0xFF9AA0A6), size: 32),
    );
  }
}
