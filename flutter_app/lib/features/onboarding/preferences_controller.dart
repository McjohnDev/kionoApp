import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/storage/local_database.dart";
import "../../core/storage/token_storage.dart";
import "../../core/network/api_exception.dart";
import "../../core/network/auth_interface.dart";
import "../../core/network/profile_api.dart";
import "../../core/state/app_session.dart";

class PreferencesState {
  const PreferencesState({
    this.isSaving = false,
    this.errorMessage,
    this.language = "en",
    this.denomination = "non_denom",
    this.interests = const [],
    this.avatarUrl,
    this.username,
    this.bio,
    this.gender,
  });

  final bool isSaving;
  final String? errorMessage;
  final String language;
  final String denomination;
  final List<String> interests;
  final String? avatarUrl;
  final String? username;
  final String? bio;
  final String? gender;

  PreferencesState copyWith({
    bool? isSaving,
    String? errorMessage,
    String? language,
    String? denomination,
    List<String>? interests,
    String? avatarUrl,
    String? username,
    String? bio,
    String? gender,
  }) {
    return PreferencesState(
      isSaving: isSaving ?? this.isSaving,
      errorMessage: errorMessage,
      language: language ?? this.language,
      denomination: denomination ?? this.denomination,
      interests: interests ?? this.interests,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      gender: gender ?? this.gender,
    );
  }
}

class PreferencesController extends StateNotifier<PreferencesState> {
  final Ref _ref;

  PreferencesController(this._ref) : super(const PreferencesState()) {
    _loadFromCurrentSession();
  }

  Future<void> _loadFromCurrentSession() async {
    final u = _ref.read(appSessionProvider).user;
    if (u == null) return;

    state = state.copyWith(
      username: u.username ?? state.username,
      bio: u.bio ?? state.bio,
      avatarUrl: u.avatarUrl ?? state.avatarUrl,
      gender: u.gender ?? state.gender,
      interests: u.interests.isNotEmpty ? u.interests : state.interests,
    );

    final cached = await LocalDatabase.instance.loadPreferencesCache(u.id);
    if (cached != null) {
      state = state.copyWith(
        language: cached["language"] as String? ?? state.language,
        denomination: cached["denomination"] as String? ?? state.denomination,
        interests: (cached["interests"] as List?)?.cast<String>() ?? state.interests,
      );
      return;
    }

    final snapshot = await _ref.read(secureTokenStorageProvider).getUserSnapshot();
    final prefs = snapshot?["preferences"] as Map<String, dynamic>?;
    if (prefs != null) {
      state = state.copyWith(
        language: prefs["language"] as String? ?? state.language,
        denomination: prefs["denomination"] as String? ?? state.denomination,
        interests: (prefs["interests"] as List?)?.cast<String>() ?? state.interests,
      );
    }
  }

  void setLanguage(String value) => state = state.copyWith(language: value);
  void setDenomination(String value) => state = state.copyWith(denomination: value);
  void setAvatarUrl(String? value) => state = state.copyWith(avatarUrl: value);
  void setUsername(String? value) => state = state.copyWith(username: value);
  void setBio(String? value) => state = state.copyWith(bio: value);
  void setGender(String? value) => state = state.copyWith(gender: value);

  void toggleInterest(String interest) {
    final current = [...state.interests];
    if (current.contains(interest)) {
      current.remove(interest);
    } else {
      current.add(interest);
    }
    state = state.copyWith(interests: current);
  }

  Future<void> save() async {
    state = state.copyWith(isSaving: true, errorMessage: null);
    try {
      await _ref.read(profileApiProvider).updatePreferences(
        PreferencesPayload(
          language: state.language,
          denomination: state.denomination,
          interests: state.interests,
        ),
        avatarUrl: state.avatarUrl,
        username: state.username,
        bio: state.bio,
        gender: state.gender,
      );
      // Re-hydrate full session user with profile fields (username is now primary display, not phone)
      final currentUser = _ref.read(appSessionProvider).user;
      if (currentUser != null) {
        _ref.read(appSessionProvider.notifier).authenticated(
          SessionUser(
            id: currentUser.id,
            email: currentUser.email,
            phone: currentUser.phone,
            avatarUrl: state.avatarUrl ?? currentUser.avatarUrl,
            username: state.username ?? currentUser.username,
            bio: state.bio ?? currentUser.bio,
            gender: state.gender ?? currentUser.gender,
            interests: currentUser.interests,
          ),
        );
      }
      await _ref.read(appSessionProvider.notifier).markPreferencesCompleted();
      final user = _ref.read(appSessionProvider).user;
      if (user != null) {
        final snapshot = {
          ...user.toSnapshot(),
          "preferences": {
            "language": state.language,
            "denomination": state.denomination,
            "interests": state.interests,
          },
        };
        await _ref.read(secureTokenStorageProvider).saveUserSnapshot(snapshot);
        await LocalDatabase.instance.saveProfileCache(user.id, snapshot);
        await LocalDatabase.instance.savePreferencesCache(user.id, {
          "language": state.language,
          "denomination": state.denomination,
          "interests": state.interests,
        });
      }
      state = state.copyWith(isSaving: false);
    } catch (e) {
      final message = e is ApiException ? e.message : "Something went wrong. Please try again.";
      state = state.copyWith(isSaving: false, errorMessage: message);
    }
  }
}

final preferencesControllerProvider =
    StateNotifierProvider<PreferencesController, PreferencesState>(
      (ref) => PreferencesController(ref),
    );
