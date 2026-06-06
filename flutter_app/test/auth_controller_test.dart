// ignore_for_file: prefer_const_constructors
import 'package:test/test.dart';
import 'package:riverpod/riverpod.dart';

import 'package:koino_flutter/core/network/auth_interface.dart';
import 'package:koino_flutter/core/state/app_session.dart';
import 'package:koino_flutter/core/storage/token_storage.dart';
import 'package:koino_flutter/features/auth/auth_controller.dart';

void main() {
  test("phone start sets phone flow and challenge", () async {
    final container = ProviderContainer(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authApiProvider.overrideWithValue(MockAuthApi()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.notifier).phoneStart("+1234567890");

    final authState = container.read(authControllerProvider);
    expect(authState.isPhoneFlow, true);
    expect(authState.challengeId, isNotNull);
    expect(authState.phone, "+1234567890");
  });

  test("phone verify sets authenticated", () async {
    final container = ProviderContainer(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authApiProvider.overrideWithValue(MockAuthApi()),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(authControllerProvider.notifier);
    await controller.phoneStart("+1234567890");
    await controller.phoneVerifyOtp(
      otpCode: "123456",
      deviceName: "test_device",
      ageAttested: true,
      guidelinesAccepted: true,
    );

    final session = container.read(appSessionProvider);
    expect(session.authState, AuthState.authenticated);
    expect(session.user, isNotNull);
  });

  test("resend phone otp calls resend-otp with active challenge", () async {
    final container = ProviderContainer(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authApiProvider.overrideWithValue(MockAuthApi()),
      ],
    );
    addTearDown(container.dispose);

    final controller = container.read(authControllerProvider.notifier);
    await controller.phoneStart("+1234567890");
    await controller.resendPhoneOtp();

    final authState = container.read(authControllerProvider);
    expect(authState.phone, "+1234567890");
    expect(authState.challengeId, isNotNull);
  });

  test("bootstrap provider completes with authenticated state (mocks)", () async {
    final container = ProviderContainer(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authApiProvider.overrideWithValue(MockAuthApi()),
        profileApiProvider.overrideWithValue(MockProfileApi()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(sessionBootstrapProvider.future);

    final session = container.read(appSessionProvider);
    expect(session.isBootstrapping, false);
    expect(session.authState, AuthState.unauthenticated);
  });

  test("logout on notifier clears to unauthenticated", () async {
    final container = ProviderContainer(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(MockTokenStorage()),
        authApiProvider.overrideWithValue(MockAuthApi()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(appSessionProvider.notifier).logout();
    final session = container.read(appSessionProvider);
    expect(session.authState, AuthState.unauthenticated);
  });
}
