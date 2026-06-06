import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../faithlink_palette.dart';

/// Full-bleed feed image with stable aspect ratio and cached network loading.
class FeedPostImage extends StatelessWidget {
  const FeedPostImage({
    super.key,
    required this.url,
    this.aspectRatio = 4 / 3,
    this.maxHeight = 420,
  });

  final String url;
  final double aspectRatio;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : MediaQuery.sizeOf(context).width;
        var height = width / aspectRatio;
        if (height > maxHeight) height = maxHeight;

        return SizedBox(
          width: double.infinity,
          height: height,
          child: _FeedImage(url: url),
        );
      },
    );
  }
}

class _FeedImage extends StatelessWidget {
  const _FeedImage({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.startsWith('assets/')) {
      return Image.asset(url, width: double.infinity, height: double.infinity, fit: BoxFit.cover);
    }
    if (url.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: url,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(
          color: FaithlinkPalette.bg,
          child: const Center(
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2, color: FaithlinkPalette.greenLight),
            ),
          ),
        ),
        errorWidget: (_, __, ___) => Container(
          color: FaithlinkPalette.bg,
          child: const Center(
            child: Icon(Icons.broken_image_outlined, size: 40, color: FaithlinkPalette.text3),
          ),
        ),
      );
    }
    final file = File(url);
    if (file.existsSync()) {
      return Image.file(file, width: double.infinity, height: double.infinity, fit: BoxFit.cover);
    }
    return Container(
      color: FaithlinkPalette.bg,
      child: const Center(child: Icon(Icons.image_not_supported_outlined, color: FaithlinkPalette.text3)),
    );
  }
}

ImageProvider<Object>? avatarImageProvider(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('assets/')) return AssetImage(url) as ImageProvider<Object>;
  if (url.startsWith('http')) return CachedNetworkImageProvider(url) as ImageProvider<Object>;
  return FileImage(File(url)) as ImageProvider<Object>;
}
