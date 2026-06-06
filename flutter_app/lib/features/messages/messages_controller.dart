import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/network/messages_api.dart";

class MessagesState {
  MessagesState({
    this.conversations = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  final List<ConversationSummary> conversations;
  final bool isLoading;
  final String? errorMessage;

  MessagesState copyWith({
    List<ConversationSummary>? conversations,
    bool? isLoading,
    String? errorMessage,
  }) {
    return MessagesState(
      conversations: conversations ?? this.conversations,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class MessagesController extends StateNotifier<MessagesState> {
  MessagesController(this._ref) : super(MessagesState()) {
    load();
  }

  final Ref _ref;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final list = await _ref.read(messagesApiProvider).listConversations();
      state = state.copyWith(conversations: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }
}

final messagesControllerProvider =
    StateNotifierProvider<MessagesController, MessagesState>((ref) {
  return MessagesController(ref);
});
