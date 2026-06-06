import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables, unnecessary_brace_in_string_interps

import "../../core/models/post.dart";
import "../../core/state/app_session.dart";
import "../../features/feed/feed_controller.dart";
import "../../features/feed/create_post_composer_sheet.dart";
import "../../features/messages/messages_tab.dart";
import "../../features/messages/start_chat.dart";
import "../../core/network/chat_socket_service.dart";
import "../../core/crypto/message_e2ee_service.dart";
import "../../features/feed/widgets/koino_post_card.dart";
import "../../features/feed/notifications_sheet.dart";
import "../../features/feed/notifications_controller.dart";
import "../../features/feed/stories_controller.dart";
import "../../features/feed/widgets/stories_rail.dart";
import "../../features/groups/groups_sheet.dart";
import "../../features/groups/groups_controller.dart";
import "../../core/models/feed_comment.dart";
import "../../core/network/feed_api.dart";
import "../../core/network/messages_api.dart";
import "../../core/network/social_api.dart";
import "../../core/network/users_api.dart";
import "faithlink_bottom_nav.dart";
import 'dart:async';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/fellowship/fellowship_terminology.dart';

ImageProvider<Object>? _avatarImageProvider(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('assets/')) return AssetImage(url) as ImageProvider<Object>;
  if (!url.startsWith('http')) return FileImage(File(url)) as ImageProvider<Object>;
  return CachedNetworkImageProvider(url) as ImageProvider<Object>;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapRealtime());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(notificationsControllerProvider.notifier).refresh(incremental: true);
      ref.read(storiesControllerProvider.notifier).refresh();
    }
  }

  Future<void> _bootstrapRealtime() async {
    try {
      await ref.read(messageE2eeServiceProvider).ensureKeysRegistered();
      await ref.read(chatSocketServiceProvider).connect();
    } catch (_) {
      // offline / backend down — chat still works via REST
    }
  }

  // Sample daily verse (in real app this would come from API or CMS)
  static const _dailyVerse =
      "For I know the plans I have for you, declares the Lord, plans to prosper you and not to harm you, plans to give you hope and a future.";
  static const _verseRef = "Jeremiah 29:11";

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final user = session.user;
    final displayName = user?.displayName ?? "Member";
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : "M";

    final tabs = <Widget>[
      _HomeFeedTab(
        displayName: displayName,
        initial: initial,
        dailyVerse: _dailyVerse,
        verseRef: _verseRef,
        onEditPreferences: () => context.go("/preferences"),
        onOpenMessages: () => setState(() => _currentIndex = 2),
      ),
      const _DiscoverTab(),
      const MessagesTab(),
      _ProfileTab(
        displayName: displayName,
        initial: initial,
        email: user?.email ?? "",
        onEditPreferences: () => context.go("/preferences"),
        onAccountSecurity: () => context.push("/account-security"),
        onSignOut: () async {
          await ref.read(appSessionProvider.notifier).logout();
          if (context.mounted) context.go("/login");
        },
      ),
    ];

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 72),
          child: IndexedStack(
            index: _currentIndex,
            children: tabs,
          ),
        ),
      ),
      bottomNavigationBar: FaithlinkBottomNav(
        currentIndex: _currentIndex,
        onTabSelected: (index) => setState(() => _currentIndex = index),
        onCreateTap: () => showCreatePostComposer(context, ref),
      ),
    );
  }
}

// ---------------------- HOME FEED TAB (social, elegant feed) ----------------------
class _HomeFeedTab extends ConsumerStatefulWidget {
  const _HomeFeedTab({
    // ignore: unused_element_parameter
    super.key,
    required this.displayName,
    required this.initial,
    required this.dailyVerse,
    required this.verseRef,
    required this.onEditPreferences,
    required this.onOpenMessages,
  });

  final String displayName;
  final String initial;
  final String dailyVerse;
  final String verseRef;
  final VoidCallback onEditPreferences;
  final VoidCallback onOpenMessages;

  @override
  ConsumerState<_HomeFeedTab> createState() => _HomeFeedTabState();
}

class _HomeFeedTabState extends ConsumerState<_HomeFeedTab> {
  int _selectedFeedTab = 0; // 0: For you, 1: Following, 2: Groups, 3: Prayer wall (matching HTML mock)
  String _searchQuery = '';
  bool _searchOpen = false;
  late final TextEditingController _searchController;
  Timer? _searchDebounce;

  // Control visibility of inline comment input per post (shown only after tapping "Comment" action)
  final Set<String> _expandedCommentPosts = <String>{};
  final Map<String, FeedComment?> _replyingTo = <String, FeedComment?>{};
  final Map<String, TextEditingController> _commentControllers = <String, TextEditingController>{};

  // For infinite scroll / auto pagination on the feed (replaces manual "Load more" button)
  late final ScrollController _feedScrollController;
  Timer? _notifPollTimer;
  Set<String> _followingIds = {};

  static const _feedBg = Color(0xFFF0F2F5);

  TextEditingController _getCommentController(String postId) {
    return _commentControllers.putIfAbsent(postId, () => TextEditingController());
  }

  String? _currentTypeForTab() {
    switch (_selectedFeedTab) {
      case 3: return 'prayer_request'; // Prayer wall tab
      default: return null;
    }
  }

  String? _currentFeedScope() {
    if (_selectedFeedTab == 1) return 'following';
    if (_selectedFeedTab == 2) return 'groups';
    return null;
  }

  String? _currentModeForTab() {
    if (_selectedFeedTab == 0) return 'ranked';
    return null;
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
            const Text(
              'Study this passage in the Bible reader on your profile tab.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadFollowingIds() async {
    try {
      final ids = await ref.read(socialApiProvider).listFollowingIds();
      if (mounted) setState(() => _followingIds = ids.toSet());
    } catch (_) {}
  }

  Future<void> _toggleFollowAuthor(String authorId, String authorName) async {
    final api = ref.read(socialApiProvider);
    final wasFollowing = _followingIds.contains(authorId);
    setState(() {
      if (wasFollowing) {
        _followingIds.remove(authorId);
      } else {
        _followingIds.add(authorId);
      }
    });
    try {
      if (wasFollowing) {
        await api.unfollowUser(authorId);
      } else {
        await api.followUser(authorId);
      }
      if (_selectedFeedTab == 1) _applyFilters();
    } catch (e) {
      setState(() {
        if (wasFollowing) {
          _followingIds.add(authorId);
        } else {
          _followingIds.remove(authorId);
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update follow for $authorName')),
        );
      }
    }
  }

  void _onSearchChanged() {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      final q = _searchController.text.trim();
      if (q == _searchQuery) return;
      setState(() => _searchQuery = q);
      _applyFilters();
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _searchOpen = false;
    });
    _applyFilters();
  }

  void _toggleSearch() {
    if (_searchOpen && _searchQuery.isNotEmpty) {
      _clearSearch();
      return;
    }
    setState(() => _searchOpen = !_searchOpen);
  }

  String _emptyFeedMessage() {
    if (_selectedFeedTab == 2) {
      final groups = ref.read(groupsControllerProvider).mine;
      if (groups.isEmpty) {
        return "Join or create a fellowship group to see posts here.\nTap Browse groups below.";
      }
      return "No group posts yet.\nShare to a group from the composer or open a group.";
    }
    if (_searchQuery.isNotEmpty) {
      return 'No posts match "$_searchQuery".\nTry a different search or clear to see all posts.';
    }
    if (_selectedFeedTab == 1) {
      return "No posts from brothers and sisters you follow yet.\nDiscover members and follow them to build your feed.";
    }
    if (_selectedFeedTab == 3) {
      return "No prayer requests on the wall yet.\nShare a prayer or join when others post.";
    }
    return "No posts yet. Be the first to share!";
  }

  void _applyFilters() {
    final t = _currentTypeForTab();
    final feed = _currentFeedScope();
    ref.read(feedControllerProvider.notifier).loadInitial(
      type: t,
      search: _searchQuery.isNotEmpty ? _searchQuery : null,
      feed: feed,
      mode: _currentModeForTab(),
    );
    // Reset scroll position for new filter set (common for tab switches in social feeds)
    if (_feedScrollController.hasClients) {
      _feedScrollController.jumpTo(0);
    }
  }

  Future<void> _createStory() async {
    final picker = ImagePicker();
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Create Story (image or video)'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'photo'),
            child: const Text('Photo'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'video'),
            child: const Text('Video'),
          ),
        ],
      ),
    );
    if (action == null) return;

    XFile? picked;
    if (action == 'photo') {
      picked = await picker.pickImage(source: ImageSource.gallery);
    } else {
      picked = await picker.pickVideo(source: ImageSource.gallery);
    }
    if (picked != null) {
      String? finalUrl = picked.path; // fallback
      try {
        final api = ref.read(feedApiProvider);
        finalUrl = await api.uploadMedia(picked.path);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Story upload to server failed, using local: $e')),
          );
        }
      }
      try {
        await ref.read(storiesControllerProvider.notifier).createStory(
          mediaUrl: finalUrl!,
          mediaType: action == 'video' ? 'video' : 'image',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Story ${action == 'video' ? 'video' : 'photo'} posted (24h)')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not post story: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final feedState = ref.watch(feedControllerProvider);
    final notifState = ref.watch(notificationsControllerProvider);
    final storiesState = ref.watch(storiesControllerProvider);

    final groupsState = ref.watch(groupsControllerProvider);
    final filteredPosts = feedState.posts;

    return RefreshIndicator(
      onRefresh: () async {
        final t = _currentTypeForTab();
        await ref.read(feedControllerProvider.notifier).refresh(
          type: t,
          search: _searchQuery.isNotEmpty ? _searchQuery : null,
          feed: _currentFeedScope(),
        );
        await ref.read(notificationsControllerProvider.notifier).refresh();
      },
      color: primary,
      child: ColoredBox(
        color: _feedBg,
        child: SingleChildScrollView(
        controller: _feedScrollController,
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // .topbar replica from faithlink_fellowship_feed.html (brand + search/msg/bell with pips)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: Row(
                children: [
                  // brand logo + name using real KoinoApp assets/branding (not FaithLink from the mock)
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/koino_logo.jpg',
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'KoinoApp',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF111D19), letterSpacing: -0.3),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // topbar-icons
                  Row(
                    children: [
                      _TopIcon(
                        icon: _searchOpen ? Icons.close : Icons.search,
                        onTap: _toggleSearch,
                      ),
                      const SizedBox(width: 6),
                      _TopIcon(
                        icon: Icons.message_outlined,
                        hasPip: true,
                        onTap: widget.onOpenMessages,
                      ),
                      const SizedBox(width: 6),
                      _TopIcon(
                        icon: Icons.notifications_outlined,
                        hasPip: notifState.unreadCount > 0,
                        onTap: () => showNotificationsSheet(context, ref),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_searchOpen)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Search posts and authors...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: _clearSearch,
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onSubmitted: (_) => _applyFilters(),
                ),
              ),

            // feed-tabs
            Container(
              color: Colors.white,
              child: Row(
                children: [
                  _FeedTab(label: "For you", selected: _selectedFeedTab == 0, onTap: () {
                    setState(() => _selectedFeedTab = 0);
                    _applyFilters();
                  }),
                  _FeedTab(label: "Following", selected: _selectedFeedTab == 1, onTap: () async {
                    setState(() => _selectedFeedTab = 1);
                    await _loadFollowingIds();
                    _applyFilters();
                  }),
                  _FeedTab(label: "Groups", selected: _selectedFeedTab == 2, onTap: () async {
                    setState(() => _selectedFeedTab = 2);
                    await ref.read(groupsControllerProvider.notifier).refresh();
                    _applyFilters();
                  }),
                  _FeedTab(label: "Prayer wall", selected: _selectedFeedTab == 3, onTap: () {
                    setState(() => _selectedFeedTab = 3);
                    _applyFilters();
                  }),
                ],
              ),
            ),

            const SizedBox(height: 4),

            if (_selectedFeedTab == 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        groupsState.mine.isEmpty
                            ? 'Browse fellowship groups'
                            : '${groupsState.mine.length} group${groupsState.mine.length == 1 ? '' : 's'}',
                        style: const TextStyle(fontSize: 13, color: Color(0xFF5A7A72)),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => showGroupsSheet(context, ref),
                      icon: const Icon(Icons.groups_2, size: 18),
                      label: const Text('Browse groups'),
                    ),
                  ],
                ),
              ),

            if (feedState.errorMessage != null)
              Material(
                color: const Color(0xFFFFECEC),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 20, color: Color(0xFFB42318)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          feedState.errorMessage!,
                          style: const TextStyle(fontSize: 13, color: Color(0xFFB42318)),
                        ),
                      ),
                      TextButton(
                        onPressed: _applyFilters,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),

            StoriesRail(
              authors: storiesState.authors,
              isLoading: storiesState.isLoading,
              onAddStory: _createStory,
            ),

            const SizedBox(height: 8),

            // Minimal create prompt
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: InkWell(
                onTap: () => showCreatePostComposer(context, ref),
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: primary.withValues(alpha: 0.1),
                        child: Text(widget.initial, style: TextStyle(color: primary, fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          "What's on your mind? Share a reflection, verse or prayer...",
                          style: TextStyle(color: Colors.grey[600], fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (feedState.isLoading && filteredPosts.isEmpty && feedState.errorMessage == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredPosts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _emptyFeedMessage(),
                        style: const TextStyle(color: Colors.grey),
                        textAlign: TextAlign.center,
                      ),
                      if (_searchQuery.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        TextButton(onPressed: _clearSearch, child: const Text('Clear search')),
                      ],
                      if (_selectedFeedTab == 2) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => showGroupsSheet(context, ref),
                          icon: const Icon(Icons.groups_2),
                          label: const Text('Browse groups'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              // Use ListView.builder (shrinkWrap + never) for the post cards section. Combined with outer
              // SingleChildScrollView + _feedScrollController listener this gives infinite auto-load behavior.
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredPosts.length,
                itemBuilder: (context, index) {
                  final post = filteredPosts[index];
                  final feedNotifier = ref.read(feedControllerProvider.notifier);
                  final comments = feedNotifier.commentsForPost(post.id, post);
                  final totalComments = feedNotifier.totalCommentCount(post.id, post);
                  final isInputOpen = _expandedCommentPosts.contains(post.id);
                  final replyTarget = _replyingTo[post.id];
                  final ctrl = _getCommentController(post.id);
                  return KoinoPostCard(
                    post: post,
                    comments: comments,
                    totalCommentCount: totalComments,
                    userInitial: widget.initial,
                    onLike: () => feedNotifier.reactToPost(post.id, 'amen'),
                    onPray: () => feedNotifier.reactToPost(post.id, 'praying'),
                    onReact: (type) => feedNotifier.reactToPost(post.id, type),
                    onComment: () async {
                      if (_expandedCommentPosts.contains(post.id)) {
                        setState(() {
                          _expandedCommentPosts.remove(post.id);
                          _replyingTo.remove(post.id);
                        });
                      } else {
                        setState(() => _expandedCommentPosts.add(post.id));
                        await feedNotifier.ensureCommentsLoaded(post.id);
                      }
                    },
                    onShare: () async {
                      final deepLink = 'koino://post/${post.id}';
                      final shareText = post.content.isNotEmpty
                          ? '${post.content}\n\n$deepLink'
                          : 'Check out this post on KoinoApp: $deepLink';
                      try {
                        await Share.share(shareText, subject: 'KoinoApp • ${post.authorName}');
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Could not open share sheet')),
                          );
                        }
                      }
                    },
                    onJoinPrayer: () => feedNotifier.joinPrayer(post.id),
                    onAuthorTap: () => context.push("/user/${post.authorId}"),
                    isFollowingAuthor: _followingIds.contains(post.authorId),
                    onFollowAuthor: post.authorId != ref.read(appSessionProvider).user?.id
                        ? () => _toggleFollowAuthor(post.authorId, post.authorName)
                        : null,
                    onMessageAuthor: post.authorId != ref.read(appSessionProvider).user?.id
                        ? () => startDirectChat(context, ref, participantUserId: post.authorId, displayName: post.authorName)
                        : null,
                    onReport: (reason) async {
                      final chosen = await showDialog<String>(
                        context: context,
                        builder: (dctx) => SimpleDialog(
                          title: const Text('Report post'),
                          children: [
                            SimpleDialogOption(onPressed: () => Navigator.pop(dctx, 'spam'), child: const Text('Spam or scam')),
                            SimpleDialogOption(onPressed: () => Navigator.pop(dctx, 'inappropriate'), child: const Text('Inappropriate content')),
                            SimpleDialogOption(onPressed: () => Navigator.pop(dctx, 'harassment'), child: const Text('Harassment or hate')),
                            SimpleDialogOption(onPressed: () => Navigator.pop(dctx, 'other'), child: const Text('Other')),
                            const Divider(),
                            SimpleDialogOption(onPressed: () => Navigator.pop(dctx), child: const Text('Cancel')),
                          ],
                        ),
                      );
                      if (chosen != null && context.mounted) {
                        await feedNotifier.reportPost(post.id, reason: chosen);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Thanks — report submitted for review ($chosen).')),
                          );
                        }
                      }
                    },
                    showCommentInput: isInputOpen,
                    isSubmittingComment: feedNotifier.isSubmittingComment(post.id),
                    commentController: ctrl,
                    replyingTo: replyTarget,
                    onClearReply: () => setState(() => _replyingTo.remove(post.id)),
                    onSubmitComment: (text) async {
                      await feedNotifier.submitComment(
                        post.id,
                        text,
                        parentId: replyTarget?.id.startsWith('preview-') == true ? null : replyTarget?.id,
                      );
                      ctrl.clear();
                      setState(() {
                        _replyingTo.remove(post.id);
                        _expandedCommentPosts.remove(post.id);
                      });
                    },
                    onReply: (comment) {
                      setState(() {
                        _expandedCommentPosts.add(post.id);
                        _replyingTo[post.id] = comment;
                      });
                      final cctrl = _getCommentController(post.id);
                      final name = comment.authorName.trim();
                      if (name.isNotEmpty && !cctrl.text.startsWith('@$name')) {
                        cctrl.text = '@$name ';
                        cctrl.selection = TextSelection.fromPosition(TextPosition(offset: cctrl.text.length));
                      }
                    },
                    onCommentLike: (c) {
                      if (c.id.startsWith('pending-') || c.id.startsWith('preview-')) return;
                      feedNotifier.likeComment(post.id, c.id);
                    },
                    onMentionTap: _openMentionProfile,
                    onVerseTap: _showVerseRef,
                  );
                },
            ),

            if (feedState.hasMore && feedState.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF006D5B)),
                  ),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchController.addListener(_onSearchChanged);
    _feedScrollController = ScrollController();
    _feedScrollController.addListener(_onFeedScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(notificationsControllerProvider.notifier).refresh();
      ref.read(storiesControllerProvider.notifier).refresh();
      _loadFollowingIds();
    });
    _notifPollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      ref.read(notificationsControllerProvider.notifier).refresh();
    });
  }

  void _onFeedScroll() {
    // Auto infinite scroll: when near bottom (within 300px), trigger loadMore for current tab filter/search
    if (!_feedScrollController.hasClients) return;
    final pos = _feedScrollController.position;
    final feedState = ref.read(feedControllerProvider);
    if (pos.pixels >= pos.maxScrollExtent - 300 &&
        feedState.hasMore &&
        !feedState.isLoading) {
      final t = _currentTypeForTab();
      ref.read(feedControllerProvider.notifier).loadMore(
        type: t,
        search: _searchQuery.isNotEmpty ? _searchQuery : null,
        feed: _currentFeedScope(),
      );
    }
  }

  @override
  void dispose() {
    _notifPollTimer?.cancel();
    _searchDebounce?.cancel();
    _searchController.dispose();
    for (final controller in _commentControllers.values) {
      controller.dispose();
    }
    _feedScrollController.dispose();
    super.dispose();
  }
}

// feed tab style matching .tab / .tab.active in the HTML mock (text + active green underline)
class _FeedTab extends StatelessWidget {
  const _FeedTab({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const t2 = Color(0xFF5A7A72);
    const g = Color(0xFF0F5C47);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: t2,
                ),
              ),
            ),
            if (selected)
              Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: const BoxDecoration(
                  color: g,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(2)),
                ),
              )
            else
              const SizedBox(height: 2),
          ],
        ),
      ),
    );
  }
}

// Small icon button matching .icon-btn + optional .notif-pip from the HTML
class _TopIcon extends StatelessWidget {
  const _TopIcon({required this.icon, this.hasPip = false, this.onTap});
  final IconData icon;
  final bool hasPip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 32,
        height: 32,
        decoration: const BoxDecoration(
          color: Color(0xFFF4F6F5),
          shape: BoxShape.circle,
        ),
        child: Stack(
          children: [
            Center(child: Icon(icon, size: 17, color: const Color(0xFF111D19))),
            if (hasPip)
              Positioned(
                top: 5,
                right: 5,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE24B4A),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------- DISCOVER TAB (social discovery) ----------------------
class _DiscoverTab extends ConsumerStatefulWidget {
  const _DiscoverTab();

  @override
  ConsumerState<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends ConsumerState<_DiscoverTab> {
  final TextEditingController _searchController = TextEditingController();
  List<DirectoryUser>? _directory;
  Set<String> _followingIds = {};
  String _discoverChip = 'All';

  @override
  void initState() {
    super.initState();
    _loadDirectory();
    _loadFollowing();
  }

  Future<void> _loadDirectory() async {
    try {
      final users = await ref.read(messagesApiProvider).listDirectoryUsers();
      if (mounted) setState(() => _directory = users);
    } catch (_) {
      if (mounted) setState(() => _directory = []);
    }
  }

  Future<void> _loadFollowing() async {
    try {
      final ids = await ref.read(socialApiProvider).listFollowingIds();
      if (mounted) setState(() => _followingIds = ids.toSet());
    } catch (_) {}
  }

  void _applyDiscoverChip(String chip) {
    setState(() => _discoverChip = chip);
    final notifier = ref.read(feedControllerProvider.notifier);
    switch (chip) {
      case 'Prayer':
        notifier.loadInitial(type: 'prayer_request');
      case 'Bible Study':
        notifier.loadInitial(search: 'bible');
      case 'Worship':
        notifier.loadInitial(search: 'worship');
      case 'Youth':
        notifier.loadInitial(search: 'youth');
      case 'Local':
        notifier.loadInitial(search: 'local');
      default:
        notifier.loadInitial();
    }
  }

  Future<void> _toggleFollow(String userId, String displayName, {String? gender}) async {
    final api = ref.read(socialApiProvider);
    final wasFollowing = _followingIds.contains(userId);
    setState(() {
      if (wasFollowing) {
        _followingIds.remove(userId);
      } else {
        _followingIds.add(userId);
      }
    });
    try {
      if (wasFollowing) {
        await api.unfollowUser(userId);
      } else {
        await api.followUser(userId);
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              wasFollowing
                  ? 'Unfollowed ${FellowshipTerminology.titledName(displayName, gender)}'
                  : FellowshipTerminology.followActionLabel(isFollowing: true, targetGender: gender),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        if (wasFollowing) {
          _followingIds.add(userId);
        } else {
          _followingIds.remove(userId);
        }
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update follow: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final feedState = ref.watch(feedControllerProvider);
    final directory = _directory ?? [];
    final selfId = ref.read(appSessionProvider).user?.id;
    final q = _searchController.text.toLowerCase();
    final filteredPeople = directory.where((u) {
      if (selfId != null && u.id == selfId) return false;
      if (q.isEmpty) return true;
      return u.displayName.toLowerCase().contains(q) ||
          (u.username?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Discover", style: theme.textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text("Find people and conversations near you.", style: theme.textTheme.bodyMedium),
          const SizedBox(height: 18),

          // Elegant search - now functional, calls real backend filter
          TextField(
            decoration: const InputDecoration(
              hintText: "Search posts and people...",
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) {
              _searchController.text = v;
              setState(() {});
              if (v.length > 2 || v.isEmpty) {
                ref.read(feedControllerProvider.notifier).loadInitial(search: v);
              }
            },
          ),
          const SizedBox(height: 16),

          // Category chips
          Wrap(
            spacing: 8,
            children: ["All", "Prayer", "Bible Study", "Local", "Youth", "Worship"].map((c) {
              final selected = _discoverChip == c;
              return FilterChip(
                label: Text(c),
                selected: selected,
                onSelected: (_) => _applyDiscoverChip(c),
                backgroundColor: selected ? theme.colorScheme.primary.withValues(alpha: 0.1) : null,
                side: selected ? BorderSide(color: theme.colorScheme.primary) : null,
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 12, bottom: 4),
                  child: Text("People", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey)),
                ),
                if (_directory == null)
                  const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                else if (filteredPeople.isEmpty)
                  const Padding(padding: EdgeInsets.all(8), child: Text("No members match your search.", style: TextStyle(color: Colors.grey)))
                else
                  ...filteredPeople.map(
                    (u) => _DiscoverPersonCard(
                      userId: u.id,
                      name: u.displayName,
                      role: u.username != null ? "@${u.username}" : "Koino member",
                      isFollowing: _followingIds.contains(u.id),
                      onOpenProfile: () => context.push("/user/${u.id}"),
                      onMessage: () => startDirectChat(context, ref, participantUserId: u.id, displayName: u.displayName),
                      gender: u.gender,
                      onFollow: () => _toggleFollow(u.id, u.displayName, gender: u.gender),
                    ),
                  ),
                // Posts from server (filtered if search sent to loadInitial)
                ...feedState.posts.map((post) => _DiscoverPostPreview(post: post)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}

class _DiscoverPersonCard extends StatelessWidget {
  const _DiscoverPersonCard({
    required this.userId,
    required this.name,
    required this.role,
    required this.isFollowing,
    required this.onOpenProfile,
    required this.onMessage,
    required this.onFollow,
    this.gender,
  });

  final String userId;
  final String name;
  final String role;
  final String? gender;
  final bool isFollowing;
  final VoidCallback onOpenProfile;
  final VoidCallback onMessage;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: primary.withValues(alpha: 0.12),
          child: Text(name[0], style: TextStyle(color: primary, fontWeight: FontWeight.w700)),
        ),
        title: InkWell(
          onTap: onOpenProfile,
          child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        subtitle: Text(role),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: onFollow,
              child: Text(
                FellowshipTerminology.followActionLabel(isFollowing: isFollowing, targetGender: gender),
              ),
            ),
            IconButton(
              onPressed: onMessage,
              icon: Icon(Icons.chat_bubble_outline, color: primary, size: 20),
              tooltip: 'Message',
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscoverPostPreview extends StatelessWidget {
  const _DiscoverPostPreview({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.format_quote_rounded, color: Color(0xFF006D5B)),
        title: Text(
          post.content.length > 80 ? '${post.content.substring(0, 80)}...' : post.content,
          style: const TextStyle(fontSize: 14),
        ),
        subtitle: Text('by ${post.authorName} • ${_shortTime(post.createdAt)}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go("/post/${post.id}"),
      ),
    );
  }

  String _shortTime(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inHours < 1) return '${d.inMinutes}m';
    if (d.inDays < 1) return '${d.inHours}h';
    return '${d.inDays}d';
  }
}

// ---------------------- VERSE TAB (beautiful dedicated experience) ----------------------
class _VerseTab extends ConsumerStatefulWidget {
  const _VerseTab({
    // ignore: unused_element_parameter
    super.key,
    required this.verse,
    required this.ref,
  });

  final String verse;
  final String ref;

  @override
  ConsumerState<_VerseTab> createState() => _VerseTabState();
}

class _VerseTabState extends ConsumerState<_VerseTab> {
  final List<Map<String, String>> _savedVerses = [];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    final otherVerses = [
      ("The Lord is my shepherd; I shall not want.", "Psalm 23:1"),
      ("Be still, and know that I am God.", "Psalm 46:10"),
      ("I can do all things through Christ who strengthens me.", "Philippians 4:13"),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      child: Column(
        children: [
          const SizedBox(height: 20),
          Icon(Icons.auto_stories_rounded, size: 42, color: primary),
          const SizedBox(height: 16),
          Text(
            "Word for today",
            style: theme.textTheme.titleMedium?.copyWith(color: primary, letterSpacing: 1.5),
          ),
          const SizedBox(height: 28),

          // Hero verse
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FBF9),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                Text(
                  '"${widget.verse}"',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 17.5,
                    fontStyle: FontStyle.italic,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  "— ${widget.ref}",
                  style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey[700]),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _savedVerses.add({"verse": widget.verse, "ref": widget.ref});
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Verse saved to your journal")),
                  );
                },
                icon: const Icon(Icons.bookmark_border_rounded),
                label: const Text("Save to my journal"),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text("Share"),
              ),
            ],
          ),

          if (_savedVerses.isNotEmpty) ...[
            const SizedBox(height: 32),
            Align(
              alignment: Alignment.centerLeft,
              child: Text("Saved verses", style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 8),
            ..._savedVerses.map((v) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('"${v["verse"]}"', style: theme.textTheme.bodyMedium),
                      Text("— ${v["ref"]}", style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                )),
          ],

          // Bible reader seed (from backlog Q1 Sprint 3)
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Text("Bible Reader (seed)", style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                ListTile(
                  dense: true,
                  title: const Text("John 3:16"),
                  subtitle: const Text("For God so loved the world..."),
                  onTap: () {
                    setState(() {
                      _savedVerses.add({"verse": "For God so loved the world...", "ref": "John 3:16"});
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Saved John 3:16 to journal")),
                    );
                  },
                ),
                ListTile(
                  dense: true,
                  title: const Text("Psalm 23"),
                  subtitle: const Text("The Lord is my shepherd..."),
                  onTap: () {
                    setState(() {
                      _savedVerses.add({"verse": "The Lord is my shepherd...", "ref": "Psalm 23"});
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Saved Psalm 23 to journal")),
                    );
                  },
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text("Open full Bible reader (coming)"),
                ),
              ],
            ),
          ),

          const SizedBox(height: 40),
          Text("More inspiration", style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          ...otherVerses.map((v) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('"${v.$1}"', style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 6),
                      Text(v.$2, style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

// ---------------------- PROFILE / ME TAB (elegant, social profile) ----------------------
class _ProfileTab extends ConsumerStatefulWidget {
  const _ProfileTab({
    // ignore: unused_element_parameter
    super.key,
    required this.displayName,
    required this.initial,
    required this.email,
    required this.onEditPreferences,
    required this.onAccountSecurity,
    required this.onSignOut,
  });

  final String displayName;
  final String initial;
  final String email;
  final VoidCallback onEditPreferences;
  final VoidCallback onAccountSecurity;
  final VoidCallback onSignOut;

  @override
  ConsumerState<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<_ProfileTab> {
  List<Post> _myPosts = [];
  bool _loadingMy = false;
  int _followerCount = 0;
  int _followingCount = 0;
  ProviderSubscription<FeedState>? _feedListener;

  @override
  void initState() {
    super.initState();
    _loadMyPosts();
    _loadSocialStats();
    // Re-load my posts when feed posts change (e.g. after creating a post on Feed tab)
    // so that "When post feed created we can't see it in me" is fixed. Server filters by authorId.
    // Use listenManual because ref.listen is only allowed inside build() for Consumer.
    _feedListener = ref.listenManual<FeedState>(feedControllerProvider, (prev, next) {
      final prevLen = prev?.posts.length ?? 0;
      if (next.posts.length > prevLen) {
        _loadMyPosts();
      }
    });
  }

  @override
  void dispose() {
    _feedListener?.close();
    super.dispose();
  }

  Future<void> _loadSocialStats() async {
    final userId = ref.read(appSessionProvider).user?.id;
    if (userId == null) return;
    try {
      final profile = await ref.read(usersApiProvider).getProfile(userId);
      if (mounted) {
        setState(() {
          _followerCount = profile.followerCount;
          _followingCount = profile.followingCount;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadMyPosts() async {
    setState(() => _loadingMy = true);
    try {
      final posts = await ref.read(feedControllerProvider.notifier).loadMyPosts();
      if (mounted) {
        setState(() {
          _myPosts = posts;
          _loadingMy = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMy = false);
    }
  }

  Widget _buildMyActivity(BuildContext context, Color primary) {
    if (_loadingMy) {
      return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    }
    if (_myPosts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text("No posts yet. Share your first reflection from the Feed!", textAlign: TextAlign.center),
      );
    }
    return Column(
      children: _myPosts.take(4).map((p) {
        final type = p.content.toLowerCase().contains("psalm") || p.content.toLowerCase().contains("lord") ? "SCRIPTURE" : "THOUGHT";
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                    child: Text(type, style: TextStyle(fontSize: 10, color: primary, fontWeight: FontWeight.w600)),
                  ),
                  const Spacer(),
                  Text("${(p.likeCount + 80)} Amens", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                p.content.length > 110 ? '${p.content.substring(0, 110)}...' : p.content,
                style: const TextStyle(height: 1.3),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.favorite_border, size: 16),
                    label: const Text("Amen"),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
                  ),
                  const SizedBox(width: 12),
                  TextButton.icon(
                    onPressed: () => context.go("/post/${p.id}"),
                    icon: const Icon(Icons.chat_bubble_outline, size: 16),
                    label: const Text("Comment"),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30)),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Cover photo header (innovative + professional, faith/nature vibe like reference)
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 140,
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/images/feed/feed_community_circle.jpg'),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black.withValues(alpha: 0.15), Colors.black.withValues(alpha: 0.35)],
                    ),
                  ),
                ),
              ),
              // Avatar overlapping (supports network, asset, or local file from gallery)
              Positioned(
                left: 20,
                bottom: -40,
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: Colors.white,
                  child: CircleAvatar(
                    radius: 40,
                    backgroundColor: primary.withValues(alpha: 0.1),
                    backgroundImage: _avatarImageProvider(ref.watch(appSessionProvider).user?.avatarUrl),
                    child: ref.watch(appSessionProvider).user?.avatarUrl == null
                        ? Text(
                            widget.initial,
                            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: primary),
                          )
                        : null,
                  ),
                ),
              ),
              // Settings icon top right
              Positioned(
                right: 12,
                top: 12,
                child: IconButton(
                  icon: const Icon(Icons.settings, color: Colors.white),
                  onPressed: widget.onAccountSecurity,
                ),
              ),
            ],
          ),

          const SizedBox(height: 48),

          // Name + badge + handle + bio (real from session: username is default display, not phone)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(widget.displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(4)),
                      child: const Text("PRO", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                Builder(builder: (ctx) {
                  final uname = ref.watch(appSessionProvider).user?.username ?? widget.displayName.toLowerCase().replaceAll(' ', '_');
                  return Text(
                    "@$uname",
                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                  );
                }),
                const SizedBox(height: 8),
                Builder(builder: (ctx) {
                  final bio = ref.watch(appSessionProvider).user?.bio;
                  return Text(
                    bio != null && bio.isNotEmpty ? bio : "Share your story with the community. Tap Edit Profile to add a bio.",
                    style: TextStyle(fontSize: 14, height: 1.3, color: bio == null || bio.isEmpty ? Colors.grey[600] : Colors.black87),
                  );
                }),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 14, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text("Community", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                    const SizedBox(width: 12),
                    Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Text("Active member", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Edit Profile + share (green pill like reference)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.onEditPreferences,
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text("Edit Profile"),
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(12),
                  ),
                  child: const Icon(Icons.share, size: 18),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Stats pills (like the reference image)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: _ProfileStat(value: _followingCount.toString(), label: "FOLLOWING")),
                Expanded(child: _ProfileStat(value: _followerCount.toString(), label: "FOLLOWERS")),
                Expanded(child: _ProfileStat(value: _myPosts.length.toString(), label: "POSTS")),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Tabs (Posts / Prayers / Amen'd)
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                _ProfileTabButton(label: "Posts", selected: true),
                _ProfileTabButton(label: "Prayers", selected: false),
                _ProfileTabButton(label: "Amen'd", selected: false),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Activity list (scripture, thought, prayer cards like reference) — real from server via loadMyPosts
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildMyActivity(context, primary),
          ),

          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: FilledButton.icon(
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const NewMessageSheet(),
                );
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text("New message"),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F5C47),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
            ),
          ),

          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: OutlinedButton.icon(
              onPressed: widget.onAccountSecurity,
              icon: const Icon(Icons.security, size: 18),
              label: const Text("Account & Security"),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Sign out (real session)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: OutlinedButton.icon(
              onPressed: widget.onSignOut,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text("Sign out"),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600], letterSpacing: 0.5)),
        ],
      ),
    );
  }
}

class _ProfileTabButton extends StatelessWidget {
  const _ProfileTabButton({required this.label, required this.selected});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: selected ? primary : Colors.transparent, width: 2.5)),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? primary : Colors.grey[700],
            ),
          ),
        ),
      ),
    );
  }
}
