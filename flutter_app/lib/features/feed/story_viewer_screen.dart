import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/network/stories_api.dart';
import 'faithlink_palette.dart';
import 'stories_controller.dart';

class StoryViewerScreen extends ConsumerStatefulWidget {
  const StoryViewerScreen({
    super.key,
    required this.authorRing,
    this.initialIndex = 0,
  });

  final StoryAuthorRing authorRing;
  final int initialIndex;

  @override
  ConsumerState<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends ConsumerState<StoryViewerScreen> {
  late int _index;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.authorRing.stories.length - 1);
    _markCurrentViewed();
  }

  Future<void> _markCurrentViewed() async {
    final story = widget.authorRing.stories[_index];
    await ref.read(storiesControllerProvider.notifier).markViewed(story.id);
  }

  void _next() {
    if (_index < widget.authorRing.stories.length - 1) {
      setState(() => _index += 1);
      _markCurrentViewed();
    } else {
      Navigator.pop(context);
    }
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index -= 1);
      _markCurrentViewed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.authorRing.stories[_index];
    final progress = (_index + 1) / widget.authorRing.stories.length;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTapUp: (d) {
                final w = MediaQuery.sizeOf(context).width;
                if (d.localPosition.dx < w * 0.35) {
                  _prev();
                } else {
                  _next();
                }
              },
              child: _StoryMedia(
                key: ValueKey(story.id),
                story: story,
                onVideoEnd: _next,
              ),
            ),
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: Colors.white24,
                      color: FaithlinkPalette.greenLight,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: FaithlinkPalette.greenLight,
                        child: Text(
                          widget.authorRing.authorName.isNotEmpty
                              ? widget.authorRing.authorName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.authorRing.authorName,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () {
                          if (_closing) return;
                          _closing = true;
                          Navigator.pop(context);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryMedia extends StatefulWidget {
  const _StoryMedia({super.key, required this.story, this.onVideoEnd});

  final StoryItem story;
  final VoidCallback? onVideoEnd;

  @override
  State<_StoryMedia> createState() => _StoryMediaState();
}

class _StoryMediaState extends State<_StoryMedia> {
  VideoPlayerController? _videoController;

  @override
  void initState() {
    super.initState();
    if (widget.story.isVideo) _initVideo();
  }

  @override
  void didUpdateWidget(_StoryMedia oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.story.id != widget.story.id) {
      _disposeVideo();
      if (widget.story.isVideo) _initVideo();
    }
  }

  Future<void> _initVideo() async {
    final url = widget.story.mediaUrl;
    final controller = url.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(url))
        : VideoPlayerController.file(File(url));
    _videoController = controller;
    await controller.initialize();
    if (!mounted) return;
    controller.setLooping(false);
    controller.addListener(_onVideoTick);
    await controller.play();
    setState(() {});
  }

  void _onVideoTick() {
    final c = _videoController;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.position >= c.value.duration) {
      widget.onVideoEnd?.call();
    }
  }

  void _disposeVideo() {
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    _videoController = null;
  }

  @override
  void dispose() {
    _disposeVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.story.isVideo) {
      final c = _videoController;
      if (c == null || !c.value.isInitialized) {
        return const Center(child: CircularProgressIndicator(color: Colors.white54));
      }
      return Center(
        child: AspectRatio(
          aspectRatio: c.value.aspectRatio,
          child: VideoPlayer(c),
        ),
      );
    }

    final url = widget.story.mediaUrl;
    if (url.startsWith('http')) {
      return CachedNetworkImage(imageUrl: url, fit: BoxFit.contain);
    }
    if (url.startsWith('assets/')) {
      return Image.asset(url, fit: BoxFit.contain);
    }
    return Image.file(File(url), fit: BoxFit.contain);
  }
}
