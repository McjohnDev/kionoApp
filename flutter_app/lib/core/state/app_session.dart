import "package:riverpod/riverpod.dart";
import "dart:convert";

import "../network/api_exception.dart";
import "../network/auth_interface.dart";
import "../storage/token_storage.dart";
import "../storage/local_database.dart";

enum AuthState { unauthenticated, pendingVerification, authenticated }

class SessionUser {
  const SessionUser({
    required this.id,
    required this.email,
    this.phone,
    this.avatarUrl,
    this.username,
    this.bio,
    this.gender,
    this.interests = const [],
  });

  final String id;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final String? username;
  final String? bio;
  final String? gender; // male | female
  final List<String> interests;

  String get displayName {
    if (username != null && username!.trim().isNotEmpty) return username!.trim();
    if (email.isNotEmpty) return email.split('@').first;
    if (phone != null && phone!.isNotEmpty) {
      final digits = phone!.replaceAll(RegExp(r'\D'), '');
      return 'user${digits.length >= 4 ? digits.substring(digits.length - 4) : digits}';
    }
    return "Member";
  }

  Map<String, dynamic> toSnapshot() => {
        "id": id,
        "email": email,
        "phone": phone,
        "avatarUrl": avatarUrl,
        "username": username,
        "bio": bio,
        "gender": gender,
        "interests": interests,
      };

  static SessionUser fromSnapshot(Map<String, dynamic> map) {
    final prefs = map["preferences"] as Map<String, dynamic>?;
    final interests = (map["interests"] as List?)?.cast<String>() ??
        (prefs?["interests"] as List?)?.cast<String>() ??
        const <String>[];
    return SessionUser(
      id: map["id"] as String,
      email: map["email"] as String? ?? "",
      phone: map["phone"] as String?,
      avatarUrl: map["avatarUrl"] as String?,
      username: map["username"] as String?,
      bio: map["bio"] as String?,
      gender: (map["gender"] ?? map["sex"]) as String?,
      interests: interests,
    );
  }
}

class AppSession {
  const AppSession({
    required this.authState,
    this.user,
    this.challengeId,
    this.preferencesCompleted = false,
    this.isBootstrapping = true,
  });

  final AuthState authState;
  final SessionUser? user;
  final String? challengeId;
  final bool preferencesCompleted;
  final bool isBootstrapping;

  AppSession copyWith({
    AuthState? authState,
    SessionUser? user,
    String? challengeId,
    bool? preferencesCompleted,
    bool? isBootstrapping,
  }) {
    return AppSession(
      authState: authState ?? this.authState,
      user: user ?? this.user,
      challengeId: challengeId ?? this.challengeId,
      preferencesCompleted: preferencesCompleted ?? this.preferencesCompleted,
      isBootstrapping: isBootstrapping ?? this.isBootstrapping,
    );
  }
}

class AppSessionNotifier extends StateNotifier<AppSession> {
  final Ref _ref;

  AppSessionNotifier(this._ref)
      : super(const AppSession(authState: AuthState.unauthenticated, isBootstrapping: true));

  void challengeIssued(String challengeId) {
    state = state.copyWith(
      authState: AuthState.pendingVerification,
      challengeId: challengeId,
      isBootstrapping: false,
    );
  }

  void authenticated(SessionUser user) {
    state = state.copyWith(
      authState: AuthState.authenticated,
      user: user,
      isBootstrapping: false,
    );
  }

  void hydrateAuthenticated(SessionUser user, bool prefsCompleted) {
    state = state.copyWith(
      authState: AuthState.authenticated,
      user: user,
      preferencesCompleted: prefsCompleted,
      isBootstrapping: false,
    );
  }

  Future<void> markPreferencesCompleted() async {
    state = state.copyWith(preferencesCompleted: true, isBootstrapping: false);
    await _ref.read(secureTokenStorageProvider).savePreferencesCompleted(true);
  }

  Future<void> logout() async {
    const deviceName = "koino-flutter";

    try {
      final storage = _ref.read(secureTokenStorageProvider);
      final refreshToken = await storage.getRefreshToken();
      final api = _ref.read(authApiProvider);

      if (refreshToken != null) {
        await api.logout(refreshToken: refreshToken, deviceName: deviceName);
        await api.logoutAll(deviceName: deviceName);
      }
    } catch (_) {}

    await _ref.read(secureTokenStorageProvider).clear();
    await LocalDatabase.instance.clearAll();
    state = const AppSession(authState: AuthState.unauthenticated, isBootstrapping: false);
  }

  void setUnauthenticated() {
    state = const AppSession(authState: AuthState.unauthenticated, isBootstrapping: false);
  }

  void cancelVerification() {
    state = state.copyWith(
      authState: AuthState.unauthenticated,
      challengeId: null,
      isBootstrapping: false,
    );
  }
}

final appSessionProvider = StateNotifierProvider<AppSessionNotifier, AppSession>(
  (ref) => AppSessionNotifier(ref),
);

Future<void> _persistUserSession(TokenStorage storage, SessionUser user, Map<String, dynamic>? preferences) async {
  final snapshot = {
    ...user.toSnapshot(),
    if (preferences != null) "preferences": preferences,
  };
  await storage.saveUserSnapshot(snapshot);
  await LocalDatabase.instance.saveProfileCache(user.id, snapshot);
  if (preferences != null && preferences.isNotEmpty) {
    await LocalDatabase.instance.savePreferencesCache(user.id, preferences);
  }
}

SessionUser? _userFromMe(dynamic me) {
  final rawInterests = (me.preferences['interests'] as List?)?.cast<String>() ?? const <String>[];
  return SessionUser(
    id: me.id as String,
    email: me.email as String? ?? "",
    phone: me.phone as String?,
    avatarUrl: me.avatarUrl as String?,
    username: me.username as String?,
    bio: me.bio as String?,
    gender: me.gender as String?,
    interests: rawInterests,
  );
}

Future<SessionUser?> _restoreCachedUser(TokenStorage storage, {String? userIdHint}) async {
  final snapshot = await storage.getUserSnapshot();
  if (snapshot != null && snapshot["id"] != null) {
    return SessionUser.fromSnapshot(snapshot);
  }

  String? userId = userIdHint;
  userId ??= _userIdFromAccessToken(await storage.getAccessToken());
  if (userId == null) return null;

  final cached = await LocalDatabase.instance.loadProfileCache(userId);
  if (cached != null && cached["id"] != null) {
    return SessionUser.fromSnapshot(cached);
  }
  return null;
}

String? _userIdFromAccessToken(String? token) {
  if (token == null) return null;
  try {
    final parts = token.split(".");
    if (parts.length < 2) return null;
    final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
    final map = jsonDecode(payload) as Map<String, dynamic>;
    return map["sub"] as String?;
  } catch (_) {
    return null;
  }
}

// Bootstrap: restore saved session so registered users skip login on reopen
final sessionBootstrapProvider = FutureProvider<void>((ref) async {
  final storage = ref.read(secureTokenStorageProvider);
  final profileApi = ref.read(profileApiProvider);
  final authApi = ref.read(authApiProvider);
  final notifier = ref.read(appSessionProvider.notifier);

  final accessToken = await storage.getAccessToken();
  final refreshToken = await storage.getRefreshToken();
  if (accessToken == null && refreshToken == null) {
    notifier.setUnauthenticated();
    return;
  }

  Future<void> hydrateFromMe(dynamic me) async {
    final user = _userFromMe(me)!;
    final prefs = Map<String, dynamic>.from(me.preferences as Map<String, dynamic>);
    await _persistUserSession(storage, user, prefs);
    final serverCompleted = me.onboardingCompleted as bool? ?? false;
    if (serverCompleted) {
      await storage.savePreferencesCompleted(true);
    }
    final prefsCompleted = serverCompleted || (await storage.getPreferencesCompleted());
    notifier.hydrateAuthenticated(user, prefsCompleted);
  }

  try {
    final me = await profileApi.getMe();
    await hydrateFromMe(me);
    return;
  } catch (e) {
    final status = e is ApiException ? e.statusCode : null;

    // Access token expired — rotate with refresh token, then retry
    if (status == 401 && refreshToken != null) {
      try {
        const deviceName = "koino-flutter";
        final session = await authApi.refresh(refreshToken: refreshToken, deviceName: deviceName);
        await storage.saveTokens(accessToken: session.accessToken, refreshToken: session.refreshToken);
        final user = SessionUser(
          id: session.user.id,
          email: session.user.email,
          phone: session.user.phone,
          avatarUrl: session.user.avatarUrl,
          username: session.user.username,
          bio: session.user.bio,
          gender: session.user.gender,
          interests: (session.preferences["interests"] as List?)?.cast<String>() ?? const [],
        );
        await _persistUserSession(storage, user, session.preferences.isNotEmpty ? session.preferences : null);
        if (session.onboardingCompleted) {
          await storage.savePreferencesCompleted(true);
        }
        try {
          final me = await profileApi.getMe();
          await hydrateFromMe(me);
        } catch (_) {
          final prefsCompleted =
              session.onboardingCompleted || (await storage.getPreferencesCompleted());
          notifier.hydrateAuthenticated(user, prefsCompleted);
        }
        return;
      } catch (_) {
        await storage.clear();
        await LocalDatabase.instance.clearAll();
        notifier.setUnauthenticated();
        return;
      }
    }

    // Network/server error — keep session using last known profile (stay logged in)
    if (status != 401) {
      final cached = await _restoreCachedUser(storage);
      if (cached != null) {
        final prefsCompleted = await storage.getPreferencesCompleted();
        notifier.hydrateAuthenticated(cached, prefsCompleted);
        return;
      }
    }

    await storage.clear();
    await LocalDatabase.instance.clearAll();
    notifier.setUnauthenticated();
  }
});
