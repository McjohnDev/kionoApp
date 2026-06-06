import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../features/account/account_security_screen.dart";
import "../../features/account/notification_preferences_screen.dart";
import "../../features/account/church_directory_screen.dart";
import "../../features/account/parental_controls_screen.dart";
import "../../features/auth/login_screen.dart";
import "../../features/auth/otp_verification_screen.dart";
import "../../features/auth/register_screen.dart";
import "../../features/feed/post_detail_screen.dart";
import "../../features/profile/follow_list_screen.dart";
import "../../features/profile/user_profile_screen.dart";
import "../../features/groups/group_detail_screen.dart";
import "../../features/messages/chat_screen.dart";
import "../../features/home/home_screen.dart";
import "../../features/onboarding/preferences_screen.dart";
import "../state/app_session.dart";

final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  // Watching ensures the router (and its redirect logic) is rebuilt when auth state changes
  ref.watch(appSessionProvider);
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: "/login",
    redirect: (context, state) {
      // Always read fresh session for redirect decisions (bootstrap, auth state, etc.)
      final currentSession = ref.read(appSessionProvider);
      if (currentSession.isBootstrapping) {
        return null; // app-level loading screen is shown until bootstrap finishes
      }

      final isAuth = currentSession.authState == AuthState.authenticated;
      final isPending = currentSession.authState == AuthState.pendingVerification;
      final isUnauth = currentSession.authState == AuthState.unauthenticated;

      if (isPending && state.matchedLocation != "/verify-otp") {
        return "/verify-otp";
      }
      if (isAuth && !currentSession.preferencesCompleted && state.matchedLocation != "/preferences") {
        return "/preferences";
      }
      if (isAuth && currentSession.preferencesCompleted) {
        if (state.matchedLocation == "/login" ||
            state.matchedLocation == "/register" ||
            state.matchedLocation == "/verify-otp") {
          return "/home";
        }
      }
      if (isAuth && !currentSession.preferencesCompleted) {
        if (state.matchedLocation == "/login" || state.matchedLocation == "/register") {
          return "/preferences";
        }
      }
      if (isUnauth &&
          state.matchedLocation != "/login" &&
          state.matchedLocation != "/register" &&
          state.matchedLocation != "/verify-otp") {
        return "/login";
      }
      return null;
    },
    routes: [
      GoRoute(path: "/register", builder: (_, __) => const RegisterScreen()),
      GoRoute(path: "/login", builder: (_, __) => const LoginScreen()),
      GoRoute(path: "/verify-otp", builder: (_, __) => const OtpVerificationScreen()),
      GoRoute(
        path: "/preferences",
        builder: (_, __) {
          final session = ref.read(appSessionProvider);
          final isOnboarding = session.authState == AuthState.authenticated && !session.preferencesCompleted;
          return PreferencesScreen(isOnboarding: isOnboarding);
        },
      ),
      GoRoute(
        path: "/home",
        builder: (_, __) => const HomeScreen(),
      ),
      GoRoute(
        path: "/chat/:id",
        builder: (context, state) {
          final id = state.pathParameters["id"]!;
          final title = state.uri.queryParameters["title"] ?? "Chat";
          final peer = state.uri.queryParameters["peer"];
          return ChatScreen(conversationId: id, title: title, peerUserId: peer);
        },
      ),
      GoRoute(
        path: "/post/:id",
        builder: (context, state) {
          final id = state.pathParameters["id"]!;
          return PostDetailScreen(postId: id);
        },
      ),
      GoRoute(
        path: "/user/:id",
        builder: (context, state) {
          final id = state.pathParameters["id"]!;
          return UserProfileScreen(userId: id);
        },
      ),
      GoRoute(
        path: "/group/:id",
        builder: (context, state) {
          final id = state.pathParameters["id"]!;
          return GroupDetailScreen(groupId: id);
        },
      ),
      GoRoute(path: "/account-security", builder: (_, __) => const AccountSecurityScreen()),
      GoRoute(path: "/notification-preferences", builder: (_, __) => const NotificationPreferencesScreen()),
      GoRoute(
        path: "/user/:id/followers",
        builder: (context, state) {
          final id = state.pathParameters["id"]!;
          return FollowListScreen(userId: id, mode: FollowListMode.followers);
        },
      ),
      GoRoute(
        path: "/user/:id/following",
        builder: (context, state) {
          final id = state.pathParameters["id"]!;
          return FollowListScreen(userId: id, mode: FollowListMode.following);
        },
      ),
      GoRoute(path: "/church-directory", builder: (_, __) => const ChurchDirectoryPlaceholderScreen()),
      GoRoute(path: "/parental-controls", builder: (_, __) => const ParentalControlsPlaceholderScreen()),
    ],
  );
});
