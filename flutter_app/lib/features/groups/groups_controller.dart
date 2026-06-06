import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/groups_api.dart';

class GroupsState {
  const GroupsState({
    this.mine = const [],
    this.discover = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<FellowshipGroup> mine;
  final List<FellowshipGroup> discover;
  final bool isLoading;
  final String? errorMessage;

  GroupsState copyWith({
    List<FellowshipGroup>? mine,
    List<FellowshipGroup>? discover,
    bool? isLoading,
    String? errorMessage,
  }) {
    return GroupsState(
      mine: mine ?? this.mine,
      discover: discover ?? this.discover,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class GroupsController extends StateNotifier<GroupsState> {
  GroupsController(this._api) : super(const GroupsState());

  final GroupsApi _api;

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final result = await _api.listGroups();
      state = GroupsState(mine: result.mine, discover: result.discover);
    } catch (_) {
      state = state.copyWith(isLoading: false, errorMessage: 'Could not load groups');
    }
  }

  Future<FellowshipGroup?> createGroup(
    String name, {
    String? description,
    String visibility = 'public',
  }) async {
    try {
      final g = await _api.createGroup(
        name: name,
        description: description,
        visibility: visibility,
      );
      await refresh();
      return g;
    } catch (_) {
      return null;
    }
  }

  Future<bool> joinGroup(String id, {String? inviteCode}) async {
    try {
      await _api.joinGroup(id, inviteCode: inviteCode);
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<FellowshipGroup?> joinGroupByCode(String code) async {
    try {
      final g = await _api.joinGroupByCode(code);
      await refresh();
      return g;
    } catch (_) {
      return null;
    }
  }

  Future<bool> leaveGroup(String id) async {
    try {
      await _api.leaveGroup(id);
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final groupsControllerProvider =
    StateNotifierProvider<GroupsController, GroupsState>((ref) {
  return GroupsController(ref.read(groupsApiProvider));
});
