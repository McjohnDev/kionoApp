import "dart:convert";
import "dart:io";

import "package:flutter/foundation.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";
import "package:riverpod/riverpod.dart";
import "package:share_plus/share_plus.dart";

import "../../core/network/account_api.dart";
import "../../core/network/api_exception.dart";
import "../../core/storage/local_database.dart";

class SecurityEvent {
  const SecurityEvent({
    required this.eventType,
    required this.createdAt,
    this.metadata,
  });

  final String eventType;
  final DateTime createdAt;
  final Map<String, dynamic>? metadata;

  factory SecurityEvent.fromJson(Map<String, dynamic> json) {
    return SecurityEvent(
      eventType: json["eventType"] as String? ?? "unknown",
      createdAt: DateTime.parse(json["createdAt"] as String),
      metadata: json["metadata"] as Map<String, dynamic>?,
    );
  }
}

class BlockedUser {
  const BlockedUser({
    required this.blockedUserId,
    required this.createdAt,
    this.username,
    this.reason,
  });

  final String blockedUserId;
  final String? username;
  final String? reason;
  final DateTime createdAt;

  factory BlockedUser.fromJson(Map<String, dynamic> json) {
    return BlockedUser(
      blockedUserId: json["blockedUserId"] as String,
      username: json["username"] as String?,
      reason: json["reason"] as String?,
      createdAt: DateTime.parse(json["createdAt"] as String),
    );
  }
}

class AccountSecurityState {
  const AccountSecurityState({
    this.isLoading = false,
    this.twoFaStatus,
    this.setupSecret,
    this.setupOtpauthUrl,
    this.securityEvents = const [],
    this.blockedUsers = const [],
    this.errorMessage,
    this.successMessage,
  });

  final bool isLoading;
  final TwoFaStatus? twoFaStatus;
  final String? setupSecret;
  final String? setupOtpauthUrl;
  final List<SecurityEvent> securityEvents;
  final List<BlockedUser> blockedUsers;
  final String? errorMessage;
  final String? successMessage;

  AccountSecurityState copyWith({
    bool? isLoading,
    TwoFaStatus? twoFaStatus,
    String? setupSecret,
    String? setupOtpauthUrl,
    List<SecurityEvent>? securityEvents,
    List<BlockedUser>? blockedUsers,
    String? errorMessage,
    String? successMessage,
    bool clearSetup = false,
    bool clearMessages = false,
  }) {
    return AccountSecurityState(
      isLoading: isLoading ?? this.isLoading,
      twoFaStatus: twoFaStatus ?? this.twoFaStatus,
      setupSecret: clearSetup ? null : (setupSecret ?? this.setupSecret),
      setupOtpauthUrl: clearSetup ? null : (setupOtpauthUrl ?? this.setupOtpauthUrl),
      securityEvents: securityEvents ?? this.securityEvents,
      blockedUsers: blockedUsers ?? this.blockedUsers,
      errorMessage: clearMessages ? null : errorMessage,
      successMessage: clearMessages ? null : successMessage,
    );
  }
}

class AccountSecurityController extends StateNotifier<AccountSecurityState> {
  AccountSecurityController(this._api) : super(const AccountSecurityState());

  final AccountApi _api;

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      final status = await _api.getTwoFaStatus();
      final eventsRes = await _api.getSecurityEvents();
      final blocksRes = await _api.listBlockedUsers();
      final events = (eventsRes["events"] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(SecurityEvent.fromJson)
          .toList();
      final blocks = (blocksRes["blocks"] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(BlockedUser.fromJson)
          .toList();
      state = state.copyWith(
        isLoading: false,
        twoFaStatus: status,
        securityEvents: events,
        blockedUsers: blocks,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }

  Future<void> startTwoFaSetup() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      final setup = await _api.setupTwoFa();
      state = state.copyWith(
        isLoading: false,
        setupSecret: setup.secret,
        setupOtpauthUrl: setup.otpauthUrl,
        successMessage: "Add this secret to your authenticator app, then enter the 6-digit code.",
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }

  Future<void> confirmTwoFa(String totpCode) async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      await _api.verifyTwoFa(totpCode);
      final status = await _api.getTwoFaStatus();
      state = state.copyWith(
        isLoading: false,
        twoFaStatus: status,
        clearSetup: true,
        successMessage: "Two-factor authentication is now enabled.",
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }

  Future<void> disableTwoFa(String totpCode) async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      await _api.disableTwoFa(totpCode);
      final status = await _api.getTwoFaStatus();
      state = state.copyWith(
        isLoading: false,
        twoFaStatus: status,
        successMessage: "Two-factor authentication disabled.",
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }

  Future<void> exportAccountData() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      final data = await _api.exportData();
      final pretty = const JsonEncoder.withIndent("  ").convert(data);
      if (kIsWeb) {
        state = state.copyWith(isLoading: false, successMessage: "Export downloaded from server.");
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, "koino-account-export.json"));
      await file.writeAsString(pretty);
      await Share.shareXFiles([XFile(file.path)], text: "KoinoApp account export");
      state = state.copyWith(isLoading: false, successMessage: "Account data exported.");
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }

  Future<bool> deleteAccount() async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      await _api.deleteAccount();
      await LocalDatabase.instance.clearAll();
      state = state.copyWith(isLoading: false, successMessage: "Account deleted.");
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
      return false;
    }
  }

  Future<void> blockUser(String blockedUserId, {String? reason}) async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      await _api.blockUser(blockedUserId, reason: reason);
      await load();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }

  Future<void> unblockUser(String blockedUserId) async {
    state = state.copyWith(isLoading: true, clearMessages: true);
    try {
      await _api.unblockUser(blockedUserId);
      await load();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException ? e.message : e.toString(),
      );
    }
  }
}

final accountSecurityControllerProvider =
    StateNotifierProvider.autoDispose<AccountSecurityController, AccountSecurityState>((ref) {
  final controller = AccountSecurityController(ref.read(accountApiProvider));
  controller.load();
  return controller;
});
