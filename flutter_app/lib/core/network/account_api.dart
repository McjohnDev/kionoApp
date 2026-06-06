import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "api_exception.dart";
import "auth_api.dart";

const String _apiBaseUrl = String.fromEnvironment(
  "API_BASE_URL",
  defaultValue: "http://localhost:4000",
);

String get _accountBase => "$_apiBaseUrl/api/v1/account";
String get _authV1Base => "$_apiBaseUrl/api/v1/auth";

class TwoFaSetupResponse {
  const TwoFaSetupResponse({
    required this.secret,
    required this.otpauthUrl,
    required this.issuer,
  });

  final String secret;
  final String otpauthUrl;
  final String issuer;
}

class TwoFaStatus {
  const TwoFaStatus({required this.enabled, required this.pendingSetup});

  final bool enabled;
  final bool pendingSetup;
}

abstract class AccountApi {
  Future<Map<String, dynamic>> exportData();
  Future<void> deleteAccount();
  Future<TwoFaSetupResponse> setupTwoFa();
  Future<void> verifyTwoFa(String totpCode);
  Future<void> disableTwoFa(String totpCode);
  Future<TwoFaStatus> getTwoFaStatus();
  Future<Map<String, dynamic>> getSecurityEvents({int limit = 30});
  Future<Map<String, dynamic>> listBlockedUsers();
  Future<void> blockUser(String blockedUserId, {String? reason});
  Future<void> unblockUser(String blockedUserId);
  Future<void> putE2eePublicKey(String publicKeyB64);
  Future<String> getE2eePublicKey();
}

class RealAccountApi implements AccountApi {
  RealAccountApi(this._dio);

  final Dio _dio;

  @override
  Future<Map<String, dynamic>> exportData() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>("$_accountBase/export");
      return res.data!;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await _dio.post("$_accountBase/delete", data: {"confirm": true});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<TwoFaSetupResponse> setupTwoFa() async {
    try {
      final res = await _dio.post<Map<String, dynamic>>("$_authV1Base/2fa/setup");
      final data = res.data!;
      return TwoFaSetupResponse(
        secret: data["secret"] as String,
        otpauthUrl: data["otpauthUrl"] as String,
        issuer: data["issuer"] as String,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> verifyTwoFa(String totpCode) async {
    try {
      await _dio.post("$_authV1Base/2fa/verify", data: {"totpCode": totpCode});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> disableTwoFa(String totpCode) async {
    try {
      await _dio.post("$_authV1Base/2fa/disable", data: {"totpCode": totpCode});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<TwoFaStatus> getTwoFaStatus() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>("$_authV1Base/2fa/status");
      final data = res.data!;
      return TwoFaStatus(
        enabled: data["enabled"] as bool? ?? false,
        pendingSetup: data["pendingSetup"] as bool? ?? false,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<Map<String, dynamic>> getSecurityEvents({int limit = 30}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        "$_accountBase/security-events",
        queryParameters: {"limit": limit},
      );
      return res.data!;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<Map<String, dynamic>> listBlockedUsers() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>("$_accountBase/blocks");
      return res.data!;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> blockUser(String blockedUserId, {String? reason}) async {
    try {
      await _dio.post("$_accountBase/blocks", data: {
        "blockedUserId": blockedUserId,
        if (reason != null && reason.isNotEmpty) "reason": reason,
      });
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> unblockUser(String blockedUserId) async {
    try {
      await _dio.delete("$_accountBase/blocks/$blockedUserId");
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> putE2eePublicKey(String publicKeyB64) async {
    try {
      await _dio.put("$_accountBase/e2ee-key", data: {"publicKeyB64": publicKeyB64});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<String> getE2eePublicKey() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>("$_accountBase/e2ee-key");
      return res.data!["publicKeyB64"] as String;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  ApiException _mapDioError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String message = e.message ?? "Network error";
    String? code;
    if (data is Map) {
      message = (data["message"] as String?) ?? message;
      code = data["error"] as String?;
    }
    return ApiException(message: message, statusCode: status, code: code);
  }
}

final accountApiProvider = Provider<AccountApi>((ref) {
  return RealAccountApi(ref.read(dioProvider));
});
