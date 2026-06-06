import "package:riverpod/riverpod.dart";

import "../../core/network/api_exception.dart";
import "../../core/network/auth_interface.dart";
import "../../core/state/app_session.dart";
import "../../core/storage/token_storage.dart";
import "../../core/push/push_service.dart";
import "../../core/storage/local_database.dart";

class AuthUiState {
  const AuthUiState({
    this.isLoading = false,
    this.errorMessage,
    this.challengeId,
    this.isPhoneFlow = false,
    this.isRegistrationFlow = false,
    this.isExistingUser = false,
    this.phone,
    this.resendAvailableAt,
    this.requiresTwoFa = false,
  });

  final bool isLoading;
  final String? errorMessage;
  final String? challengeId;
  final bool isPhoneFlow;
  final bool isRegistrationFlow;
  final bool isExistingUser;
  final String? phone;
  final DateTime? resendAvailableAt;
  final bool requiresTwoFa;

  AuthUiState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? challengeId,
    bool? isPhoneFlow,
    bool? isRegistrationFlow,
    bool? isExistingUser,
    String? phone,
    DateTime? resendAvailableAt,
    bool? requiresTwoFa,
  }) {
    return AuthUiState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      challengeId: challengeId ?? this.challengeId,
      isPhoneFlow: isPhoneFlow ?? this.isPhoneFlow,
      isRegistrationFlow: isRegistrationFlow ?? this.isRegistrationFlow,
      isExistingUser: isExistingUser ?? this.isExistingUser,
      phone: phone ?? this.phone,
      resendAvailableAt: resendAvailableAt ?? this.resendAvailableAt,
      requiresTwoFa: requiresTwoFa ?? this.requiresTwoFa,
    );
  }
}

class AuthController extends StateNotifier<AuthUiState> {
  final Ref _ref;

  AuthController(this._ref) : super(const AuthUiState());

  Future<void> phoneStart(
    String phone, {
    bool ageAttested = false,
    bool guidelinesAccepted = false,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final api = _ref.read(authApiProvider);
      final response = await api.phoneStart(
        phone,
        ageAttested: ageAttested,
        guidelinesAccepted: guidelinesAccepted,
      );
      _ref.read(appSessionProvider.notifier).challengeIssued(response.challengeId);
      state = state.copyWith(
        isLoading: false,
        challengeId: response.challengeId,
        errorMessage: null,
        isPhoneFlow: true,
        isRegistrationFlow: ageAttested && guidelinesAccepted,
        isExistingUser: response.existingUser,
        phone: phone,
        resendAvailableAt: response.resendAvailableAt,
      );
    } catch (e) {
      final message = e is ApiException ? e.message : e.toString();
      state = state.copyWith(isLoading: false, errorMessage: message);
    }
  }

  Future<void> phoneVerifyOtp({
    required String otpCode,
    required String deviceName,
    bool ageAttested = false,
    bool guidelinesAccepted = false,
    String? totpCode,
  }) async {
    final challengeId = state.challengeId ?? _ref.read(appSessionProvider).challengeId;
    if (challengeId == null) {
      state = state.copyWith(errorMessage: "No active challenge");
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final api = _ref.read(authApiProvider);
      final session = await api.phoneVerify(
        challengeId: challengeId,
        otpCode: otpCode,
        deviceName: deviceName,
        ageAttested: ageAttested,
        guidelinesAccepted: guidelinesAccepted,
        totpCode: totpCode,
      );

      await _ref.read(secureTokenStorageProvider).saveTokens(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );

      final interests = (session.preferences["interests"] as List?)?.cast<String>() ?? const <String>[];
      final user = SessionUser(
        id: session.user.id,
        email: session.user.email,
        phone: session.user.phone,
        avatarUrl: session.user.avatarUrl,
        username: session.user.username,
        bio: session.user.bio,
        gender: session.user.gender,
        interests: interests,
      );

      final snapshot = {
        ...user.toSnapshot(),
        "preferences": session.preferences,
        "onboardingCompleted": session.onboardingCompleted,
      };
      await _ref.read(secureTokenStorageProvider).saveUserSnapshot(snapshot);
      await LocalDatabase.instance.saveProfileCache(session.user.id, snapshot);
      if (session.preferences.isNotEmpty) {
        await LocalDatabase.instance.savePreferencesCache(session.user.id, session.preferences);
      }

      if (session.onboardingCompleted) {
        await _ref.read(secureTokenStorageProvider).savePreferencesCompleted(true);
        _ref.read(appSessionProvider.notifier).hydrateAuthenticated(user, true);
      } else {
        await _ref.read(secureTokenStorageProvider).savePreferencesCompleted(false);
        _ref.read(appSessionProvider.notifier).authenticated(user);
      }

      await _ref.read(pushServiceProvider).registerIfAuthenticated();

      state = state.copyWith(isLoading: false, errorMessage: null, requiresTwoFa: false);
    } catch (e) {
      final message = e is ApiException ? e.message : e.toString();
      final code = e is ApiException ? e.code : null;
      state = state.copyWith(
        isLoading: false,
        errorMessage: message,
        requiresTwoFa: code == "two_fa_required",
      );
    }
  }

  Future<void> cancelPhoneVerification() async {
    final challengeId = state.challengeId ?? _ref.read(appSessionProvider).challengeId;
    if (challengeId != null) {
      try {
        await _ref.read(authApiProvider).cancelChallenge(challengeId);
      } catch (_) {}
    }
    _ref.read(appSessionProvider.notifier).cancelVerification();
    state = const AuthUiState();
  }

  Future<void> resendPhoneOtp() async {
    final challengeId = state.challengeId ?? _ref.read(appSessionProvider).challengeId;
    if (challengeId == null) {
      state = state.copyWith(errorMessage: "No active verification session");
      return;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _ref.read(authApiProvider).resendOtp(challengeId);
      state = state.copyWith(
        isLoading: false,
        resendAvailableAt: DateTime.now().add(const Duration(seconds: 60)),
      );
    } catch (e) {
      final message = e is ApiException ? e.message : e.toString();
      state = state.copyWith(isLoading: false, errorMessage: message);
    }
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthUiState>(
  (ref) => AuthController(ref),
);
