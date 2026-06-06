import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../core/network/social_api.dart";

class FollowListScreen extends ConsumerStatefulWidget {
  const FollowListScreen({
    super.key,
    required this.userId,
    required this.mode,
    this.title,
  });

  final String userId;
  final FollowListMode mode;
  final String? title;

  @override
  ConsumerState<FollowListScreen> createState() => _FollowListScreenState();
}

enum FollowListMode { followers, following }

class _FollowListScreenState extends ConsumerState<FollowListScreen> {
  List<SocialUserSummary> _users = [];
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
      final api = ref.read(socialApiProvider);
      final users = widget.mode == FollowListMode.followers
          ? await api.listFollowers(widget.userId)
          : await api.listFollowing(widget.userId);
      if (!mounted) return;
      setState(() {
        _users = users;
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

  @override
  Widget build(BuildContext context) {
    final screenTitle = widget.title ??
        (widget.mode == FollowListMode.followers ? "Brothers & Sisters" : "Following");

    return Scaffold(
      appBar: AppBar(title: Text(screenTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text("Retry")),
                    ],
                  ),
                )
              : _users.isEmpty
                  ? Center(
                      child: Text(
                        widget.mode == FollowListMode.followers
                            ? "No followers yet."
                            : "Not following anyone yet.",
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        itemCount: _users.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final u = _users[i];
                          final name = u.displayName;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: u.avatarUrl != null ? NetworkImage(u.avatarUrl!) : null,
                              child: u.avatarUrl == null
                                  ? Text(name.isNotEmpty ? name[0].toUpperCase() : "?")
                                  : null,
                            ),
                            title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: u.username != null ? Text("@${u.username}") : null,
                            onTap: () => context.push("/user/${u.id}"),
                          );
                        },
                      ),
                    ),
    );
  }
}
