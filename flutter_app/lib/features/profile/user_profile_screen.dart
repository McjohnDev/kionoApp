import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../core/fellowship/fellowship_terminology.dart";
import "../../core/network/social_api.dart";
import "../../core/network/users_api.dart";
import "../../core/models/post.dart";
import "../messages/start_chat.dart";

class UserProfileScreen extends ConsumerStatefulWidget {
  const UserProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends ConsumerState<UserProfileScreen> {
  PublicUserProfile? _profile;
  List<Post> _posts = [];
  bool _loading = true;
  bool _followBusy = false;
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
      final api = ref.read(usersApiProvider);
      final results = await Future.wait([
        api.getProfile(widget.userId),
        api.getUserPosts(widget.userId),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as PublicUserProfile;
        _posts = results[1] as List<Post>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _toggleFollow() async {
    final profile = _profile;
    if (profile == null || profile.isSelf || _followBusy) return;

    final social = ref.read(socialApiProvider);
    final wasFollowing = profile.isFollowing;
    setState(() {
      _followBusy = true;
      _profile = PublicUserProfile(
        id: profile.id,
        username: profile.username,
        avatarUrl: profile.avatarUrl,
        bio: profile.bio,
        followerCount: profile.followerCount + (wasFollowing ? -1 : 1),
        followingCount: profile.followingCount,
        isFollowing: !wasFollowing,
        isSelf: profile.isSelf,
        gender: profile.gender,
      );
    });

    try {
      if (wasFollowing) {
        await social.unfollowUser(profile.id);
      } else {
        await social.followUser(profile.id);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _profile = profile);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Could not update follow: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text("Profile")),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null || _profile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Profile")),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error ?? "Profile not found", textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text("Retry")),
              ],
            ),
          ),
        ),
      );
    }

    final profile = _profile!;
    final initial = profile.displayName.isNotEmpty
        ? profile.displayName[0].toUpperCase()
        : "?";

    return Scaffold(
      appBar: AppBar(
        title: Text(profile.displayName),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const SizedBox(height: 16),
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundColor: primary.withValues(alpha: 0.12),
                backgroundImage: _avatarProvider(profile.avatarUrl),
                child: profile.avatarUrl == null
                    ? Text(initial, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: primary))
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                profile.displayName,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
            Center(
              child: Text(
                "@${profile.username}",
                style: TextStyle(color: Colors.grey[600], fontSize: 14),
              ),
            ),
            if (profile.bio != null && profile.bio!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  profile.bio!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.35),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: _Stat(
                      value: "${profile.followerCount}",
                      label: FellowshipTerminology.brothersAndSisters,
                      onTap: () => context.push("/user/${profile.id}/followers"),
                    ),
                  ),
                  Expanded(
                    child: _Stat(
                      value: "${profile.followingCount}",
                      label: "Following",
                      onTap: () => context.push("/user/${profile.id}/following"),
                    ),
                  ),
                  Expanded(child: _Stat(value: "${_posts.length}", label: "Posts")),
                ],
              ),
            ),
            if (!profile.isSelf) ...[
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _followBusy ? null : _toggleFollow,
                        style: FilledButton.styleFrom(
                          backgroundColor: profile.isFollowing ? Colors.grey[200] : primary,
                          foregroundColor: profile.isFollowing ? Colors.black87 : Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        child: Text(
                          FellowshipTerminology.followActionLabel(
                            isFollowing: profile.isFollowing,
                            targetGender: profile.gender,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: () => startDirectChat(
                        context,
                        ref,
                        participantUserId: profile.id,
                        displayName: profile.displayName,
                      ),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      child: const Text("Message"),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text("Posts", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 8),
            if (_posts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text("No posts to show yet.", style: TextStyle(color: Colors.grey))),
              )
            else
              ..._posts.map(
                (p) => ListTile(
                  title: Text(
                    p.content.length > 120 ? "${p.content.substring(0, 120)}..." : p.content,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text("${p.likeCount} Amens · ${_formatDate(p.createdAt)}"),
                  onTap: () => context.push("/post/${p.id}"),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays > 0) return "${diff.inDays}d ago";
    if (diff.inHours > 0) return "${diff.inHours}h ago";
    return "${diff.inMinutes.clamp(1, 59)}m ago";
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.onTap});

  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
    if (onTap == null) return child;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: child);
  }
}

ImageProvider<Object>? _avatarProvider(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith("assets/")) return AssetImage(url);
  if (url.startsWith("http")) return NetworkImage(url);
  return null;
}
