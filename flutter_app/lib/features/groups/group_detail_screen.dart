import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/post.dart';
import '../../core/network/feed_api.dart';
import '../../core/network/groups_api.dart';
import '../../core/network/users_api.dart';
import '../feed/faithlink_palette.dart';
import '../feed/widgets/koino_post_card.dart';
import 'groups_controller.dart';

class GroupDetailScreen extends ConsumerStatefulWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends ConsumerState<GroupDetailScreen> {
  FellowshipGroup? _group;
  List<Post> _posts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final group = await ref.read(groupsApiProvider).getGroup(widget.groupId);
      final posts = await ref.read(feedApiProvider).listPosts(feed: 'groups', groupId: widget.groupId);
      if (!mounted) return;
      setState(() {
        _group = group;
        _posts = posts;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load group';
      });
    }
  }

  Future<void> _toggleMembership() async {
    final group = _group;
    if (group == null) return;

    if (group.isMember) {
      final ok = await ref.read(groupsControllerProvider.notifier).leaveGroup(group.id);
      if (ok && mounted) await _load();
      return;
    }

    String? inviteCode;
    if (group.visibility == 'private') {
      inviteCode = await _promptInviteCode();
      if (inviteCode == null || inviteCode.isEmpty) return;
    }

    final optimistic = FellowshipGroup(
      id: group.id,
      name: group.name,
      creatorId: group.creatorId,
      visibility: group.visibility,
      createdAt: group.createdAt,
      description: group.description,
      memberCount: group.memberCount + 1,
      isMember: true,
      myRole: 'member',
    );
    setState(() => _group = optimistic);

    final ok = await ref.read(groupsControllerProvider.notifier).joinGroup(group.id, inviteCode: inviteCode);
    if (!mounted) return;
    if (ok) {
      await _load();
    } else {
      setState(() => _group = group);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            group.visibility == 'private'
                ? 'Invalid invite code — ask the group owner for a new one.'
                : 'Could not join group',
          ),
        ),
      );
    }
  }

  Future<String?> _promptInviteCode() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Private group'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Invite code',
            hintText: 'Enter code from group owner',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Join')),
        ],
      ),
    );
    ctrl.dispose();
    return code;
  }

  Future<void> _copyInviteCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invite code copied')));
    }
  }

  Future<void> _regenerateInviteCode() async {
    final group = _group;
    if (group == null) return;
    try {
      final updated = await ref.read(groupsApiProvider).regenerateInviteCode(group.id);
      if (mounted) setState(() => _group = updated);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not regenerate invite code')));
      }
    }
  }

  Future<void> _openMentionProfile(String mention) async {
    final name = mention.startsWith('@') ? mention.substring(1) : mention;
    final lookup = await ref.read(usersApiProvider).lookupByUsername(name);
    if (lookup != null && mounted) context.push('/user/${lookup.id}');
  }

  void _showVerseRef(String verseRef) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(verseRef, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Study this passage in the Bible reader on your profile tab.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Future<void> _react(Post post, String reactionType) async {
    try {
      final updated = await ref.read(feedApiProvider).reactPost(post.id, reactionType: reactionType);
      if (!mounted) return;
      setState(() {
        _posts = _posts.map((p) => p.id == post.id ? updated : p).toList();
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: FaithlinkPalette.greenLight)),
      );
    }
    if (_error != null || _group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Group')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'Group not found'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final group = _group!;

    return Scaffold(
      appBar: AppBar(
        title: Text(group.name),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Icon(
                  group.visibility == 'private' ? Icons.lock : Icons.groups_2,
                  size: 40,
                  color: FaithlinkPalette.greenLight,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${group.memberCount} members${group.visibility == 'private' ? ' · Private' : ' · Public'}',
                        style: const TextStyle(color: FaithlinkPalette.text2),
                      ),
                      if (group.description != null)
                        Text(group.description!, style: const TextStyle(fontSize: 14)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (group.inviteCode != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Invite code', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      SelectableText(
                        group.inviteCode!,
                        style: const TextStyle(fontSize: 22, letterSpacing: 2, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => _copyInviteCode(group.inviteCode!),
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy'),
                          ),
                          TextButton.icon(
                            onPressed: () => Share.share('Join my Koino group with code: ${group.inviteCode}'),
                            icon: const Icon(Icons.share),
                            label: const Text('Share'),
                          ),
                          if (group.myRole == 'owner')
                            TextButton(
                              onPressed: _regenerateInviteCode,
                              child: const Text('New code'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (group.isMember)
              OutlinedButton(onPressed: _toggleMembership, child: const Text('Leave group'))
            else
              FilledButton(
                onPressed: _toggleMembership,
                style: FilledButton.styleFrom(backgroundColor: FaithlinkPalette.greenLight),
                child: const Text('Join group'),
              ),
            const SizedBox(height: 20),
            const Text('Group feed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (_posts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No posts in this group yet.\nShare something when you post — pick this group in the composer.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: FaithlinkPalette.text3),
                ),
              )
            else
              ..._posts.map(
                (post) => KoinoPostCard(
                  post: post,
                  comments: const [],
                  totalCommentCount: post.commentCount,
                  userInitial: 'Y',
                  onLike: () => _react(post, 'amen'),
                  onPray: () => _react(post, 'praying'),
                  onReact: (type) => _react(post, type),
                  onComment: () => context.push('/post/${post.id}'),
                  onShare: () async {
                    await Share.share(
                      'koino://group/${group.id}\nkoino://post/${post.id}\n${post.content}',
                      subject: 'KoinoApp • ${group.name}',
                    );
                  },
                  onJoinPrayer: () async {
                    await ref.read(feedApiProvider).joinPrayer(post.id);
                    await _load();
                  },
                  onAuthorTap: () => context.push('/user/${post.authorId}'),
                  onMentionTap: _openMentionProfile,
                  onVerseTap: _showVerseRef,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
