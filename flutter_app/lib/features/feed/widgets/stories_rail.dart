import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/stories_api.dart';
import '../stories_controller.dart';
import '../story_viewer_screen.dart';

class StoriesRail extends ConsumerWidget {
  const StoriesRail({
    super.key,
    required this.authors,
    required this.onAddStory,
    this.isLoading = false,
  });

  final List<StoryAuthorRing> authors;
  final VoidCallback onAddStory;
  final bool isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 78,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(left: 4, right: 8),
        children: [
          _StoryCircle(
            label: 'Add story',
            isAdd: true,
            onTap: onAddStory,
          ),
          if (isLoading && authors.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          for (final ring in authors)
            _StoryCircle(
              label: ring.authorName,
              imageUrl: ring.previewUrl.isNotEmpty ? ring.previewUrl : ring.authorAvatarUrl,
              hasUnseen: ring.hasUnseen,
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StoryViewerScreen(authorRing: ring),
                  ),
                );
                if (context.mounted) {
                  ref.read(storiesControllerProvider.notifier).refresh();
                }
              },
            ),
        ],
      ),
    );
  }
}

class _StoryCircle extends StatelessWidget {
  const _StoryCircle({
    required this.label,
    required this.onTap,
    this.imageUrl,
    this.isAdd = false,
    this.hasUnseen = false,
  });

  final String label;
  final VoidCallback onTap;
  final String? imageUrl;
  final bool isAdd;
  final bool hasUnseen;

  static const _g = Color(0xFF0F5C47);
  static const _gp = Color(0xFFE1F5EE);
  static const _gb = Color(0xFF9FE1CB);

  @override
  Widget build(BuildContext context) {
    BoxDecoration? ringDeco;
    Color ringColor = _g;
    if (isAdd) {
      ringDeco = BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _gb, width: 2),
        color: _gp,
      );
    } else if (hasUnseen) {
      ringDeco = BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF0F5C47), Color(0xFFC89A2E)],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              padding: isAdd ? EdgeInsets.zero : const EdgeInsets.all(2.5),
              decoration: ringDeco ?? BoxDecoration(shape: BoxShape.circle, color: ringColor),
              child: ClipOval(child: _buildAvatar()),
            ),
            const SizedBox(height: 3),
            SizedBox(
              width: 58,
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, color: Color(0xFF5A7A72)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    if (isAdd) {
      return Container(
        color: _gp,
        child: const Center(
          child: Text('+', style: TextStyle(fontSize: 26, color: _g, fontWeight: FontWeight.w300)),
        ),
      );
    }
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return Container(
        color: _g,
        child: Center(
          child: Text(
            label.isNotEmpty ? label[0].toUpperCase() : '?',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
    if (url.startsWith('http')) {
      return CachedNetworkImage(imageUrl: url, fit: BoxFit.cover);
    }
    if (url.startsWith('assets/')) {
      return Image.asset(url, fit: BoxFit.cover);
    }
    return Image.file(File(url), fit: BoxFit.cover);
  }
}
