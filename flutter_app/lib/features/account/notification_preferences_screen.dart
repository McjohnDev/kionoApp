import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/network/auth_interface.dart";
import "../../core/network/profile_api.dart";

class NotificationPreferencesState {
  const NotificationPreferencesState({
    this.isLoading = false,
    this.isSaving = false,
    this.errorMessage,
    this.pushEnabled = true,
    this.pushComments = true,
    this.pushReactions = true,
    this.pushSocial = true,
    this.pushGroups = true,
    this.pushPosts = true,
  });

  final bool isLoading;
  final bool isSaving;
  final String? errorMessage;
  final bool pushEnabled;
  final bool pushComments;
  final bool pushReactions;
  final bool pushSocial;
  final bool pushGroups;
  final bool pushPosts;

  NotificationPreferencesState copyWith({
    bool? isLoading,
    bool? isSaving,
    String? errorMessage,
    bool? pushEnabled,
    bool? pushComments,
    bool? pushReactions,
    bool? pushSocial,
    bool? pushGroups,
    bool? pushPosts,
  }) {
    return NotificationPreferencesState(
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: errorMessage,
      pushEnabled: pushEnabled ?? this.pushEnabled,
      pushComments: pushComments ?? this.pushComments,
      pushReactions: pushReactions ?? this.pushReactions,
      pushSocial: pushSocial ?? this.pushSocial,
      pushGroups: pushGroups ?? this.pushGroups,
      pushPosts: pushPosts ?? this.pushPosts,
    );
  }
}

class NotificationPreferencesController extends StateNotifier<NotificationPreferencesState> {
  NotificationPreferencesController(this._api) : super(const NotificationPreferencesState()) {
    load();
  }

  final ProfileApi _api;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final prefs = await _api.getNotificationPreferences();
      state = NotificationPreferencesState(
        pushEnabled: prefs.pushEnabled,
        pushComments: prefs.pushComments,
        pushReactions: prefs.pushReactions,
        pushSocial: prefs.pushSocial,
        pushGroups: prefs.pushGroups,
        pushPosts: prefs.pushPosts,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> save() async {
    state = state.copyWith(isSaving: true, errorMessage: null);
    try {
      await _api.updateNotificationPreferences(
        pushEnabled: state.pushEnabled,
        pushComments: state.pushComments,
        pushReactions: state.pushReactions,
        pushSocial: state.pushSocial,
        pushGroups: state.pushGroups,
        pushPosts: state.pushPosts,
      );
      state = state.copyWith(isSaving: false);
    } catch (e) {
      state = state.copyWith(isSaving: false, errorMessage: e.toString());
    }
  }

  void setPushEnabled(bool v) => state = state.copyWith(pushEnabled: v);
  void setPushComments(bool v) => state = state.copyWith(pushComments: v);
  void setPushReactions(bool v) => state = state.copyWith(pushReactions: v);
  void setPushSocial(bool v) => state = state.copyWith(pushSocial: v);
  void setPushGroups(bool v) => state = state.copyWith(pushGroups: v);
  void setPushPosts(bool v) => state = state.copyWith(pushPosts: v);
}

final notificationPreferencesControllerProvider =
    StateNotifierProvider<NotificationPreferencesController, NotificationPreferencesState>((ref) {
  return NotificationPreferencesController(ref.read(profileApiProvider));
});

class NotificationPreferencesScreen extends ConsumerWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationPreferencesControllerProvider);
    final notifier = ref.read(notificationPreferencesControllerProvider.notifier);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Notification preferences"),
        backgroundColor: primary,
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: state.isSaving ? null : () => notifier.save(),
            child: state.isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text("Save", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (state.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(state.errorMessage!, style: const TextStyle(color: Colors.red)),
                  ),
                SwitchListTile(
                  title: const Text("Push notifications"),
                  subtitle: const Text("Master switch for device alerts"),
                  value: state.pushEnabled,
                  onChanged: notifier.setPushEnabled,
                ),
                const Divider(),
                SwitchListTile(
                  title: const Text("Comments & mentions"),
                  value: state.pushComments && state.pushEnabled,
                  onChanged: state.pushEnabled ? notifier.setPushComments : null,
                ),
                SwitchListTile(
                  title: const Text("Reactions & prayers"),
                  value: state.pushReactions && state.pushEnabled,
                  onChanged: state.pushEnabled ? notifier.setPushReactions : null,
                ),
                SwitchListTile(
                  title: const Text("Follows & social"),
                  value: state.pushSocial && state.pushEnabled,
                  onChanged: state.pushEnabled ? notifier.setPushSocial : null,
                ),
                SwitchListTile(
                  title: const Text("Group activity"),
                  value: state.pushGroups && state.pushEnabled,
                  onChanged: state.pushEnabled ? notifier.setPushGroups : null,
                ),
                SwitchListTile(
                  title: const Text("New posts from people you follow"),
                  value: state.pushPosts && state.pushEnabled,
                  onChanged: state.pushEnabled ? notifier.setPushPosts : null,
                ),
              ],
            ),
    );
  }
}
