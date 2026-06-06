import "dart:io";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:image_picker/image_picker.dart";

import "../../core/network/feed_api.dart";
import "../../core/state/app_session.dart";
import "../groups/groups_controller.dart";
import "faithlink_palette.dart";
import "feed_controller.dart";

enum _ComposerType { text, photo, video, scripture, prayer, testimony }

void showCreatePostComposer(BuildContext context, WidgetRef ref) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: false,
    builder: (ctx) => const _CreatePostComposerSheet(),
  );
}

class _CreatePostComposerSheet extends ConsumerStatefulWidget {
  const _CreatePostComposerSheet();

  @override
  ConsumerState<_CreatePostComposerSheet> createState() => _CreatePostComposerSheetState();
}

class _CreatePostComposerSheetState extends ConsumerState<_CreatePostComposerSheet> {
  static const _maxChars = 280;

  final _textController = TextEditingController();
  final _scBook = TextEditingController();
  final _scChapter = TextEditingController();
  final _scVerse = TextEditingController();
  final _scText = TextEditingController();

  _ComposerType _type = _ComposerType.text;
  String _visibility = "public";
  bool _audienceOpen = false;
  bool _anonPrayer = false;
  String _scVersion = "NIV";
  String _prayerCategory = "Healing";
  final Set<String> _testimonyTags = {"Healing"};
  final List<String> _photoUrls = [];
  String? _videoUrl;
  bool _posting = false;
  String? _selectedGroupId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(groupsControllerProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scBook.dispose();
    _scChapter.dispose();
    _scVerse.dispose();
    _scText.dispose();
    super.dispose();
  }

  bool get _hasContent {
    final body = _textController.text.trim();
    if (body.isNotEmpty) return true;
    if (_type == _ComposerType.scripture && _scText.text.trim().isNotEmpty) return true;
    if (_type == _ComposerType.photo && _photoUrls.isNotEmpty) return true;
    if (_type == _ComposerType.video && _videoUrl != null) return true;
    return false;
  }

  String get _title => switch (_type) {
        _ComposerType.text => "Create post",
        _ComposerType.photo => "Share photos",
        _ComposerType.video => "Share video",
        _ComposerType.scripture => "Share scripture",
        _ComposerType.prayer => "Prayer request",
        _ComposerType.testimony => "My testimony",
      };

  String get _placeholder => switch (_type) {
        _ComposerType.text => "What's on your heart today…",
        _ComposerType.photo => "Add a caption for your photos…",
        _ComposerType.video => "Tell your community about this video…",
        _ComposerType.scripture => "Add a reflection or context for this verse…",
        _ComposerType.prayer => "Describe your prayer need. Your community is here for you…",
        _ComposerType.testimony =>
          "Share what God has done in your life — every testimony encourages someone…",
      };

  String _backendPostType() => switch (_type) {
        _ComposerType.scripture => "scripture",
        _ComposerType.prayer => "prayer_request",
        _ComposerType.testimony => "testimony",
        _ => "text",
      };

  String? _scriptureRef() {
    final b = _scBook.text.trim();
    final ch = _scChapter.text.trim();
    final v = _scVerse.text.trim();
    if (b.isEmpty && ch.isEmpty && v.isEmpty) return null;
    final ref = [
      b,
      if (ch.isNotEmpty && v.isNotEmpty) "$ch:$v" else if (ch.isNotEmpty) ch else v,
    ].where((s) => s.isNotEmpty).join(" ");
    return "$ref · $_scVersion";
  }

  String _buildPostContent() {
    final body = _textController.text.trim();
    if (_type == _ComposerType.scripture) {
      final verse = _scText.text.trim();
      if (verse.isNotEmpty && body.isEmpty) return "“$verse”";
      if (verse.isNotEmpty) return "$body\n\n“$verse”";
    }
    if (_type == _ComposerType.prayer && _prayerCategory.isNotEmpty) {
      return body.isEmpty ? "[${_prayerCategory}]" : "[$_prayerCategory] $body";
    }
    if (_type == _ComposerType.testimony && _testimonyTags.isNotEmpty) {
      final tags = _testimonyTags.join(", ");
      return body.isEmpty ? "#$tags" : "$body\n\n#$tags";
    }
    return body.isEmpty ? "Shared a moment." : body;
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    try {
      final url = await ref.read(feedApiProvider).uploadMedia(picked.path);
      setState(() {
        if (_photoUrls.length < 6) _photoUrls.add(url);
        _type = _ComposerType.photo;
      });
    } catch (e) {
      setState(() {
        if (_photoUrls.length < 6) _photoUrls.add(picked.path);
        _type = _ComposerType.photo;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Upload failed (using local): $e")),
        );
      }
    }
  }

  Future<void> _pickVideo() async {
    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (picked == null) return;
    try {
      final url = await ref.read(feedApiProvider).uploadMedia(picked.path);
      setState(() {
        _videoUrl = url;
        _type = _ComposerType.video;
      });
    } catch (e) {
      setState(() {
        _videoUrl = picked.path;
        _type = _ComposerType.video;
      });
    }
  }

  Future<void> _submit() async {
    if (!_hasContent || _posting) return;
    setState(() => _posting = true);
    try {
      final imageUrl = _type == _ComposerType.photo && _photoUrls.isNotEmpty
          ? _photoUrls.first
          : (_type == _ComposerType.video ? _videoUrl : null);
      await ref.read(feedControllerProvider.notifier).createPost(
            _buildPostContent(),
            postType: _backendPostType(),
            imageUrl: imageUrl,
            visibility: _visibility,
            scriptureRef: _type == _ComposerType.scripture ? _scriptureRef() : null,
            groupId: _selectedGroupId,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Could not post: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final displayName = _anonPrayer && _type == _ComposerType.prayer
        ? "Anonymous"
        : (session.user?.displayName ?? "Member");
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : "M";
    final len = _textController.text.length;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.42,
      maxChildSize: 1.0,
      snap: true,
      snapSizes: const [0.42, 0.88, 1.0],
      builder: (context, scrollController) {
        final topPad = MediaQuery.of(context).padding.top;
        final isFull = scrollController.hasClients &&
            scrollController.position.pixels > 0 &&
            scrollController.position.viewportDimension > 0;

        return Material(
          color: FaithlinkPalette.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: FaithlinkPalette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              _TopBar(
                title: _title,
                canPost: _hasContent && !_posting,
                posting: _posting,
                onClose: () => Navigator.of(context).pop(),
                onPost: _submit,
              ),
              _TypeStrip(type: _type, onType: (t) => setState(() => _type = t)),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                    top: isFull ? topPad * 0.15 : 0,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _AuthorRow(
                            displayName: displayName,
                            initial: initial,
                            avatarUrl: session.user?.avatarUrl,
                            visibilityLabel: _visibilityLabel(),
                            audienceOpen: _audienceOpen,
                            onAudienceTap: () => setState(() => _audienceOpen = !_audienceOpen),
                          ),
                          if (_audienceOpen) _AudiencePicker(
                            selected: _visibilityLabel(),
                            onSelect: (label, value) {
                              setState(() {
                                _visibility = value;
                                _audienceOpen = false;
                              });
                            },
                          ),
                          if (ref.watch(groupsControllerProvider).mine.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String?>(
                              value: _selectedGroupId,
                              decoration: const InputDecoration(
                                labelText: 'Post to group (optional)',
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem<String?>(value: null, child: Text('Main feed')),
                                ...ref.watch(groupsControllerProvider).mine.map(
                                  (g) => DropdownMenuItem<String?>(value: g.id, child: Text(g.name)),
                                ),
                              ],
                              onChanged: (v) => setState(() => _selectedGroupId = v),
                            ),
                          ],
                          TextField(
                            controller: _textController,
                            maxLength: _maxChars,
                            maxLines: null,
                            minLines: 4,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.6,
                              color: FaithlinkPalette.text,
                            ),
                            decoration: InputDecoration(
                              hintText: _placeholder,
                              hintStyle: const TextStyle(color: FaithlinkPalette.text3),
                              border: InputBorder.none,
                              counterText: "",
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              "$len / $_maxChars",
                              style: TextStyle(
                                fontSize: 10,
                                color: len > 240 ? FaithlinkPalette.red : FaithlinkPalette.text3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_type == _ComposerType.photo) _PhotoPanel(urls: _photoUrls, onAdd: _pickPhoto, onRemove: (i) => setState(() => _photoUrls.removeAt(i))),
                    if (_type == _ComposerType.video) _VideoPanel(url: _videoUrl, onPick: _pickVideo, onClear: () => setState(() => _videoUrl = null)),
                    if (_type == _ComposerType.scripture)
                      _ScripturePanel(
                        book: _scBook,
                        chapter: _scChapter,
                        verse: _scVerse,
                        text: _scText,
                        version: _scVersion,
                        onVersion: (v) => setState(() => _scVersion = v),
                        onChanged: () => setState(() {}),
                      ),
                    if (_type == _ComposerType.prayer)
                      _PrayerPanel(
                        category: _prayerCategory,
                        anon: _anonPrayer,
                        onCategory: (c) => setState(() => _prayerCategory = c),
                        onAnon: (v) => setState(() => _anonPrayer = v),
                      ),
                    if (_type == _ComposerType.testimony)
                      _TestimonyPanel(
                        selected: _testimonyTags,
                        onToggle: (tag) {
                          setState(() {
                            if (_testimonyTags.contains(tag)) {
                              _testimonyTags.remove(tag);
                            } else {
                              _testimonyTags.add(tag);
                            }
                            if (_testimonyTags.isEmpty) _testimonyTags.add(tag);
                          });
                        },
                      ),
                    _AddOnsRow(),
                    if (_hasContent) _LivePreview(
                      displayName: displayName,
                      initial: initial,
                      audience: _visibilityLabel(),
                      body: _textController.text.trim(),
                      scriptureVerse: _type == _ComposerType.scripture ? _scText.text.trim() : null,
                      scriptureRef: _scriptureRef(),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
              _ComposerToolbar(
                onPhoto: () {
                  setState(() => _type = _ComposerType.photo);
                  _pickPhoto();
                },
                onVideo: () {
                  setState(() => _type = _ComposerType.video);
                  _pickVideo();
                },
                onScripture: () => setState(() => _type = _ComposerType.scripture),
                canPost: _hasContent && !_posting,
                onPost: _submit,
              ),
            ],
          ),
        );
      },
    );
  }

  String _visibilityLabel() => switch (_visibility) {
        "friends" => "Brothers & Sisters only",
        "private" => "Only me",
        _ => "Public",
      };
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.canPost,
    required this.posting,
    required this.onClose,
    required this.onPost,
  });

  final String title;
  final bool canPost;
  final bool posting;
  final VoidCallback onClose;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: FaithlinkPalette.border)),
      ),
      child: Row(
        children: [
          Material(
            color: FaithlinkPalette.bg,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onClose,
              child: const SizedBox(
                width: 32,
                height: 32,
                child: Icon(Icons.close, size: 20, color: FaithlinkPalette.text),
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: FaithlinkPalette.text),
            ),
          ),
          Material(
            color: canPost ? FaithlinkPalette.green : FaithlinkPalette.text3,
            borderRadius: BorderRadius.circular(100),
            child: InkWell(
              borderRadius: BorderRadius.circular(100),
              onTap: canPost ? onPost : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: posting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text("Post", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeStrip extends StatelessWidget {
  const _TypeStrip({required this.type, required this.onType});

  final _ComposerType type;
  final ValueChanged<_ComposerType> onType;

  @override
  Widget build(BuildContext context) {
    final chips = <(_ComposerType, String, IconData, Color bg, Color border, Color fg)>[
      (_ComposerType.text, "Text", Icons.format_align_left, FaithlinkPalette.bg, FaithlinkPalette.border2, FaithlinkPalette.text),
      (_ComposerType.photo, "Photo", Icons.photo_outlined, FaithlinkPalette.bluePale, FaithlinkPalette.blueBorder, FaithlinkPalette.blue),
      (_ComposerType.video, "Video", Icons.videocam_outlined, FaithlinkPalette.coralPale, FaithlinkPalette.coralBorder, FaithlinkPalette.coral),
      (_ComposerType.scripture, "Scripture", Icons.menu_book_outlined, FaithlinkPalette.greenPale, FaithlinkPalette.greenBorder, FaithlinkPalette.greenDark),
      (_ComposerType.prayer, "Prayer", Icons.local_fire_department_outlined, FaithlinkPalette.goldPale, FaithlinkPalette.goldBorder, const Color(0xFF633806)),
      (_ComposerType.testimony, "Testimony", Icons.star_outline, FaithlinkPalette.purplePale, FaithlinkPalette.purpleBorder, FaithlinkPalette.purple),
    ];

    return Container(
      height: 48,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: FaithlinkPalette.border)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final c = chips[i];
          final active = type == c.$1;
          return GestureDetector(
            onTap: () => onType(c.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: active ? c.$4 : FaithlinkPalette.card,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: active ? c.$5 : FaithlinkPalette.border, width: 1.5),
              ),
              child: Row(
                children: [
                  Icon(c.$3, size: 14, color: active ? c.$6 : FaithlinkPalette.text2),
                  const SizedBox(width: 5),
                  Text(
                    c.$2,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? c.$6 : FaithlinkPalette.text2,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AuthorRow extends StatelessWidget {
  const _AuthorRow({
    required this.displayName,
    required this.initial,
    required this.avatarUrl,
    required this.visibilityLabel,
    required this.audienceOpen,
    required this.onAudienceTap,
  });

  final String displayName;
  final String initial;
  final String? avatarUrl;
  final String visibilityLabel;
  final bool audienceOpen;
  final VoidCallback onAudienceTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: FaithlinkPalette.greenLight,
          backgroundImage: _avatarProvider(avatarUrl),
          child: avatarUrl == null
              ? Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13))
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(displayName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              GestureDetector(
                onTap: onAudienceTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: FaithlinkPalette.bg,
                    border: Border.all(color: FaithlinkPalette.border),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.public, size: 12, color: FaithlinkPalette.text2),
                      const SizedBox(width: 4),
                      Text(visibilityLabel, style: const TextStyle(fontSize: 10, color: FaithlinkPalette.text2)),
                      Icon(audienceOpen ? Icons.expand_less : Icons.expand_more, size: 14, color: FaithlinkPalette.text2),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

ImageProvider<Object>? _avatarProvider(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith("assets/")) return AssetImage(url);
  if (!url.startsWith("http")) return FileImage(File(url));
  return NetworkImage(url);
}

class _AudiencePicker extends StatelessWidget {
  const _AudiencePicker({required this.selected, required this.onSelect});

  final String selected;
  final void Function(String label, String value) onSelect;

  @override
  Widget build(BuildContext context) {
    final options = [
      ("Public", "public", Icons.public, "Anyone on KoinoApp"),
      ("Brothers & Sisters only", "friends", Icons.people_outline, "Brothers and sisters who follow you"),
      ("Only me", "private", Icons.lock_outline, "Private — just you"),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border.all(color: FaithlinkPalette.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: FaithlinkPalette.border),
            ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: FaithlinkPalette.bg,
                child: Icon(options[i].$3, size: 16, color: FaithlinkPalette.text2),
              ),
              title: Text(options[i].$1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              subtitle: Text(options[i].$4, style: const TextStyle(fontSize: 10)),
              trailing: selected == options[i].$1
                  ? const CircleAvatar(
                      radius: 9,
                      backgroundColor: FaithlinkPalette.greenLight,
                      child: Icon(Icons.check, size: 12, color: Colors.white),
                    )
                  : null,
              onTap: () => onSelect(options[i].$1, options[i].$2),
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotoPanel extends StatelessWidget {
  const _PhotoPanel({required this.urls, required this.onAdd, required this.onRemove});

  final List<String> urls;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      label: "Photos",
      icon: Icons.photo_outlined,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
        itemCount: urls.length + 1,
        itemBuilder: (context, i) {
          if (i == urls.length) {
            return GestureDetector(
              onTap: onAdd,
              child: Container(
                decoration: BoxDecoration(
                  color: FaithlinkPalette.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: FaithlinkPalette.border, width: 1.5, style: BorderStyle.solid),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, color: FaithlinkPalette.text3),
                    SizedBox(height: 4),
                    Text("Add photo", style: TextStyle(fontSize: 9, color: FaithlinkPalette.text3)),
                  ],
                ),
              ),
            );
          }
          final url = urls[i];
          return Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _mediaImage(url),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => onRemove(i),
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.close, size: 10, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _VideoPanel extends StatelessWidget {
  const _VideoPanel({required this.url, required this.onPick, required this.onClear});

  final String? url;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      label: "Video",
      icon: Icons.videocam_outlined,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: url == null
            ? GestureDetector(
                onTap: onPick,
                child: Container(
                  decoration: BoxDecoration(
                    color: FaithlinkPalette.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: FaithlinkPalette.border, width: 1.5),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.videocam_outlined, size: 28, color: FaithlinkPalette.text3),
                      SizedBox(height: 6),
                      Text("Add video", style: TextStyle(fontSize: 11, color: FaithlinkPalette.text3)),
                    ],
                  ),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ColoredBox(
                      color: FaithlinkPalette.greenDark,
                      child: url!.startsWith("http")
                          ? null
                          : Image.file(File(url!), fit: BoxFit.cover),
                    ),
                  ),
                  Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), shape: BoxShape.circle),
                      child: const Icon(Icons.play_arrow, color: FaithlinkPalette.green),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: onClear,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.close, size: 10, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ScripturePanel extends StatelessWidget {
  const _ScripturePanel({
    required this.book,
    required this.chapter,
    required this.verse,
    required this.text,
    required this.version,
    required this.onVersion,
    required this.onChanged,
  });

  final TextEditingController book;
  final TextEditingController chapter;
  final TextEditingController verse;
  final TextEditingController text;
  final String version;
  final ValueChanged<String> onVersion;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final preview = text.text.trim();
    return _Panel(
      label: "Scripture reference",
      icon: Icons.menu_book_outlined,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FaithlinkPalette.greenPale,
          borderRadius: BorderRadius.circular(12),
          border: const Border(left: BorderSide(color: FaithlinkPalette.greenLight, width: 3)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(flex: 2, child: _ScInput(controller: book, hint: "Book (e.g. Psalm)", onChanged: onChanged)),
                const SizedBox(width: 8),
                Expanded(child: _ScInput(controller: chapter, hint: "Ch.", onChanged: onChanged)),
                const SizedBox(width: 8),
                Expanded(child: _ScInput(controller: verse, hint: "Vs.", onChanged: onChanged)),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: text,
              maxLines: 3,
              onChanged: (_) => onChanged(),
              style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13, height: 1.65, color: FaithlinkPalette.greenDark),
              decoration: const InputDecoration(
                hintText: "Paste or type the verse text…",
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8)), borderSide: BorderSide(color: FaithlinkPalette.greenBorder)),
                contentPadding: EdgeInsets.all(10),
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: version,
              items: ["NIV", "ESV", "KJV", "NLT", "NASB", "AMP"]
                  .map((v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(fontSize: 11))))
                  .toList(),
              onChanged: (v) {
                if (v != null) onVersion(v);
                onChanged();
              },
              decoration: const InputDecoration(
                filled: true,
                fillColor: Colors.white,
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8)), borderSide: BorderSide(color: FaithlinkPalette.greenBorder)),
              ),
            ),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("PREVIEW", style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Color(0xFF085041), letterSpacing: 0.7)),
                    const SizedBox(height: 4),
                    Text("“$preview”", style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12, color: FaithlinkPalette.greenDark, height: 1.6)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScInput extends StatelessWidget {
  const _ScInput({required this.controller, required this.hint, required this.onChanged});

  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: FaithlinkPalette.greenBorder)),
      ),
    );
  }
}

class _PrayerPanel extends StatelessWidget {
  const _PrayerPanel({
    required this.category,
    required this.anon,
    required this.onCategory,
    required this.onAnon,
  });

  final String category;
  final bool anon;
  final ValueChanged<String> onCategory;
  final ValueChanged<bool> onAnon;

  static const _cats = [
    ("Healing", Icons.favorite_border),
    ("Guidance", Icons.explore_outlined),
    ("Family", Icons.people_outline),
    ("Finance", Icons.payments_outlined),
    ("Work", Icons.work_outline),
    ("Other", Icons.more_horiz),
  ];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      label: "Prayer request details",
      icon: Icons.local_fire_department_outlined,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FaithlinkPalette.goldPale,
          borderRadius: BorderRadius.circular(12),
          border: const Border(left: BorderSide(color: FaithlinkPalette.gold, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Prayer category", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF633806))),
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 2.8,
              children: [
                for (final c in _cats)
                  GestureDetector(
                    onTap: () => onCategory(c.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: category == c.$1 ? FaithlinkPalette.gold : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: category == c.$1 ? FaithlinkPalette.gold : FaithlinkPalette.goldBorder, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Icon(c.$2, size: 15, color: category == c.$1 ? Colors.white : const Color(0xFF633806)),
                          const SizedBox(width: 6),
                          Text(c.$1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: category == c.$1 ? Colors.white : const Color(0xFF633806))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Post anonymously", style: TextStyle(fontSize: 11, color: Color(0xFF633806))),
                Switch(
                  value: anon,
                  onChanged: onAnon,
                  activeTrackColor: FaithlinkPalette.gold,
                  activeThumbColor: Colors.white,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TestimonyPanel extends StatelessWidget {
  const _TestimonyPanel({required this.selected, required this.onToggle});

  final Set<String> selected;
  final ValueChanged<String> onToggle;

  static const _tags = ["Healing", "Provision", "Breakthrough", "Salvation", "Restoration", "Answered prayer", "Other"];

  @override
  Widget build(BuildContext context) {
    return _Panel(
      label: "Testimony tags",
      icon: Icons.star_outline,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FaithlinkPalette.purplePale,
          borderRadius: BorderRadius.circular(12),
          border: const Border(left: BorderSide(color: FaithlinkPalette.purpleBorder, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("What did God do?", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: FaithlinkPalette.purple)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                for (final t in _tags)
                  GestureDetector(
                    onTap: () => onToggle(t),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: selected.contains(t) ? FaithlinkPalette.purple : Colors.white,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(color: selected.contains(t) ? FaithlinkPalette.purple : FaithlinkPalette.purpleBorder, width: 1.5),
                      ),
                      child: Text(t, style: TextStyle(fontSize: 11, color: selected.contains(t) ? Colors.white : FaithlinkPalette.purple)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text("Selected: ${selected.join(", ")}", style: const TextStyle(fontSize: 11, color: FaithlinkPalette.purple)),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.label, required this.icon, required this.child});

  final String label;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: FaithlinkPalette.text3),
              const SizedBox(width: 5),
              Text(label.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: FaithlinkPalette.text3)),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _AddOnsRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final item in [
            (Icons.mood, "Feeling"),
            (Icons.location_on_outlined, "Location"),
            (Icons.alternate_email, "Tag"),
            (Icons.event_outlined, "Event"),
          ])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: FaithlinkPalette.bg,
                border: Border.all(color: FaithlinkPalette.border),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(item.$1, size: 14, color: FaithlinkPalette.text2),
                  const SizedBox(width: 4),
                  Text(item.$2, style: const TextStyle(fontSize: 11, color: FaithlinkPalette.text2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LivePreview extends StatelessWidget {
  const _LivePreview({
    required this.displayName,
    required this.initial,
    required this.audience,
    required this.body,
    this.scriptureVerse,
    this.scriptureRef,
  });

  final String displayName;
  final String initial;
  final String audience;
  final String body;
  final String? scriptureVerse;
  final String? scriptureRef;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("LIVE PREVIEW", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: FaithlinkPalette.text3)),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: FaithlinkPalette.border2, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: FaithlinkPalette.greenLight,
                        child: Text(initial, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(displayName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            Row(
                              children: [
                                const Icon(Icons.schedule, size: 11, color: FaithlinkPalette.text3),
                                const Text(" Just now · ", style: TextStyle(fontSize: 10, color: FaithlinkPalette.text3)),
                                const Icon(Icons.public, size: 11, color: FaithlinkPalette.text3),
                                Text(" $audience", style: const TextStyle(fontSize: 10, color: FaithlinkPalette.text3)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Align(alignment: Alignment.centerLeft, child: Text(body, style: const TextStyle(fontSize: 12, height: 1.55))),
                  ),
                if (scriptureVerse != null && scriptureVerse!.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: FaithlinkPalette.greenPale,
                      borderRadius: BorderRadius.circular(8),
                      border: const Border(left: BorderSide(color: FaithlinkPalette.greenLight, width: 3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("SCRIPTURE", style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Color(0xFF085041))),
                        Text("“$scriptureVerse”", style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12, color: FaithlinkPalette.greenDark, height: 1.6)),
                        if (scriptureRef != null)
                          Text(scriptureRef!, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: FaithlinkPalette.greenLight)),
                      ],
                    ),
                  ),
                const Divider(height: 1),
                Row(
                  children: [
                    _PreviewAction(Icons.volunteer_activism_outlined, "Amen", FaithlinkPalette.greenLight),
                    _PreviewAction(Icons.local_fire_department_outlined, "Pray", FaithlinkPalette.text2),
                    _PreviewAction(Icons.chat_bubble_outline, "Comment", FaithlinkPalette.text2),
                    _PreviewAction(Icons.share_outlined, "Share", FaithlinkPalette.text2),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewAction extends StatelessWidget {
  const _PreviewAction(this.icon, this.label, this.color);

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 10, color: color)),
          ],
        ),
      ),
    );
  }
}

class _ComposerToolbar extends StatelessWidget {
  const _ComposerToolbar({
    required this.onPhoto,
    required this.onVideo,
    required this.onScripture,
    required this.canPost,
    required this.onPost,
  });

  final VoidCallback onPhoto;
  final VoidCallback onVideo;
  final VoidCallback onScripture;
  final bool canPost;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 14,
        right: 14,
        top: 8,
        bottom: 8 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: FaithlinkPalette.card,
        border: Border(top: BorderSide(color: FaithlinkPalette.border)),
      ),
      child: Row(
        children: [
          _ToolBtn(icon: Icons.photo_outlined, onTap: onPhoto),
          _ToolBtn(icon: Icons.videocam_outlined, onTap: onVideo),
          _ToolBtn(icon: Icons.menu_book_outlined, onTap: onScripture),
          _ToolBtn(icon: Icons.gif_outlined, onTap: () {}),
          _ToolBtn(icon: Icons.emoji_emotions_outlined, onTap: () {}),
          Container(width: 1, height: 24, color: FaithlinkPalette.border, margin: const EdgeInsets.symmetric(horizontal: 4)),
          Material(
            color: canPost ? FaithlinkPalette.green : FaithlinkPalette.text3,
            borderRadius: BorderRadius.circular(100),
            child: InkWell(
              borderRadius: BorderRadius.circular(100),
              onTap: canPost ? onPost : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.send, size: 15, color: Colors.white),
                    const SizedBox(width: 6),
                    Text("Post", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: canPost ? 1 : 0.7))),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 36,
        height: 36,
        child: Icon(icon, size: 20, color: FaithlinkPalette.text2),
      ),
    );
  }
}

Widget _mediaImage(String url) {
  if (url.startsWith("http")) {
    return Image.network(url, fit: BoxFit.cover);
  }
  if (url.startsWith("assets/")) {
    return Image.asset(url, fit: BoxFit.cover);
  }
  return Image.file(File(url), fit: BoxFit.cover);
}
