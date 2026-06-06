import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "app.dart";
import "core/network/account_api.dart";
import "core/network/auth_api.dart";
import "core/network/auth_interface.dart";
import "core/network/profile_api.dart";
import "core/storage/secure_token_storage.dart";
import "core/storage/token_storage.dart";

void main() {
  // Make errors visible instead of white screen
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    // Also print to console in case the on-screen error is not visible
    // ignore: avoid_print
    print('FlutterError: ${details.exception}');
    // ignore: avoid_print
    print(details.stack);
  };

  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: Colors.red.shade900,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Text(
            'Error: ${details.exception}\n\n${details.stack}',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      ),
    );
  };

  runApp(
    ProviderScope(
      overrides: [
        secureTokenStorageProvider.overrideWithValue(SecureTokenStorage()),
        authApiProvider.overrideWith((ref) {
          final dio = ref.read(dioProvider);
          return RealAuthApi(dio);
        }),
        profileApiProvider.overrideWith((ref) {
          final dio = ref.read(dioProvider);
          return RealProfileApi(dio);
        }),
        accountApiProvider.overrideWith((ref) {
          final dio = ref.read(dioProvider);
          return RealAccountApi(dio);
        }),
      ],
      child: const KoinoApp(),
    ),
  );
}
