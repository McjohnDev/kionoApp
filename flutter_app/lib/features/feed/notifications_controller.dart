import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/social_api.dart';

class NotificationsState {
  const NotificationsState({
    this.notifications = const [],
    this.unreadCount = 0,
    this.isLoading = false,
  });

  final List<AppNotification> notifications;
  final int unreadCount;
  final bool isLoading;

  NotificationsState copyWith({
    List<AppNotification>? notifications,
    int? unreadCount,
    bool? isLoading,
  }) {
    return NotificationsState(
      notifications: notifications ?? this.notifications,
      unreadCount: unreadCount ?? this.unreadCount,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class NotificationsController extends StateNotifier<NotificationsState> {
  NotificationsController(this._ref) : super(const NotificationsState());

  final Ref _ref;

  Future<void> refresh({bool incremental = false}) async {
    state = state.copyWith(isLoading: true);
    try {
      final since = incremental && state.notifications.isNotEmpty
          ? state.notifications.first.createdAt
          : null;
      final result = await _ref.read(socialApiProvider).listNotifications(since: since);
      final merged = incremental && since != null
          ? _dedupeById([...result.notifications, ...state.notifications])
          : result.notifications;
      state = NotificationsState(
        notifications: merged,
        unreadCount: result.unreadCount,
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> markRead(String id) async {
    try {
      await _ref.read(socialApiProvider).markRead(id);
      state = state.copyWith(
        notifications: state.notifications.map((n) {
          if (n.id != id) return n;
          return AppNotification(
            id: n.id,
            type: n.type,
            actorId: n.actorId,
            actorName: n.actorName,
            targetId: n.targetId,
            body: n.body,
            readAt: DateTime.now().toIso8601String(),
            createdAt: n.createdAt,
          );
        }).toList(),
        unreadCount: (state.unreadCount - 1).clamp(0, 999),
      );
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    try {
      await _ref.read(socialApiProvider).markAllRead();
      state = state.copyWith(
        notifications: state.notifications
            .map((n) => AppNotification(
                  id: n.id,
                  type: n.type,
                  actorId: n.actorId,
                  actorName: n.actorName,
                  targetId: n.targetId,
                  body: n.body,
                  readAt: n.readAt ?? DateTime.now().toIso8601String(),
                  createdAt: n.createdAt,
                ))
            .toList(),
        unreadCount: 0,
      );
    } catch (_) {}
  }

  Future<void> acceptFriendRequest(String requestId) async {
    await _ref.read(socialApiProvider).acceptFriendRequest(requestId);
    await refresh();
  }

  Future<void> declineFriendRequest(String requestId) async {
    await _ref.read(socialApiProvider).declineFriendRequest(requestId);
    await refresh();
  }

  /// Follow the actor from a legacy friend-request notification and clear the request.
  Future<void> followFromNotification({
    required String actorId,
    String? requestId,
  }) async {
    final api = _ref.read(socialApiProvider);
    await api.followUser(actorId);
    if (requestId != null) {
      try {
        await api.declineFriendRequest(requestId);
      } catch (_) {}
    }
    await refresh();
  }
}

List<AppNotification> _dedupeById(List<AppNotification> list) {
  final seen = <String>{};
  return list.where((n) => seen.add(n.id)).toList();
}

final notificationsControllerProvider =
    StateNotifierProvider<NotificationsController, NotificationsState>((ref) {
  return NotificationsController(ref);
});
