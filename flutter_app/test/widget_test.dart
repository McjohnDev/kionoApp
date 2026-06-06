// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:koino_flutter/app.dart';
import 'package:koino_flutter/core/network/auth_interface.dart';
import 'package:koino_flutter/core/storage/token_storage.dart';

void main() {
  testWidgets('KoinoApp smoke test - builds without immediate crash', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureTokenStorageProvider.overrideWithValue(MockTokenStorage()),
          authApiProvider.overrideWithValue(MockAuthApi()),
          profileApiProvider.overrideWithValue(MockProfileApi()),
        ],
        child: const KoinoApp(),
      ),
    );

    // Pump a frame; if it reaches here without compile/runtime error in pump, smoke test passes.
    // Overrides for auth/profile prevent real network calls during bootstrap.
    await tester.pump();

    // Basic sanity: the root KoinoApp widget exists in the tree.
    expect(find.byType(KoinoApp), findsOneWidget);
  });
}
