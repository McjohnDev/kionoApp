import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "../storage/token_storage.dart";
import "api_exception.dart";
import "auth_interface.dart";
import "auth_models.dart";

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 10)));

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final storage = ref.read(secureTokenStorageProvider);
        final token = await storage.getAccessToken();
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          final storage = ref.read(secureTokenStorageProvider);
          final refreshToken = await storage.getRefreshToken();
          if (refreshToken != null) {
            try {
              const deviceName = "koino-flutter";
              final refreshDio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 10)));
              final res = await refreshDio.post<Map<String, dynamic>>(
                "$_apiBaseUrl/api/v1/auth/refresh-token",
                data: {
                  "refreshToken": refreshToken,
                  "deviceName": deviceName,
                },
              );

              final data = res.data!;
              final newAccess = data["accessToken"] as String;
              final newRefresh = data["refreshToken"] as String;

              await storage.saveTokens(accessToken: newAccess, refreshToken: newRefresh);

              final opts = error.requestOptions;
              opts.headers['Authorization'] = 'Bearer $newAccess';
              final response = await dio.fetch(opts);
              return handler.resolve(response);
            } catch (_) {
              await storage.clear();
            }
          }
        }
        handler.next(error);
      },
    ),
  );

  return dio;
});

const String _apiBaseUrl = String.fromEnvironment(
  "API_BASE_URL",
  defaultValue: "http://localhost:4000",
);

String get _authV1Base => "$_apiBaseUrl/api/v1/auth";

class RealAuthApi implements AuthApi {
  RealAuthApi(this._dio);

  final Dio _dio;

  @override
  Future<RegisterStartResponse> phoneStart(
    String phone, {
    bool ageAttested = false,
    bool guidelinesAccepted = false,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        "$_authV1Base/register-phone",
        data: {
          "phone": phone,
          if (ageAttested) "ageAttested": true,
          if (guidelinesAccepted) "guidelinesAccepted": true,
        },
      );

      final data = res.data!;
      return RegisterStartResponse(
        challengeId: data["challengeId"] as String,
        expiresAt: DateTime.parse(data["expiresAt"] as String),
        resendAvailableAt: DateTime.parse(data["resendAvailableAt"] as String),
        existingUser: data["existingUser"] as bool? ?? false,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<AuthSessionResponse> phoneVerify({
    required String challengeId,
    required String otpCode,
    required String deviceName,
    bool ageAttested = false,
    bool guidelinesAccepted = false,
    String? totpCode,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        "$_authV1Base/verify-phone",
        data: {
          "challengeId": challengeId,
          "otpCode": otpCode,
          "deviceName": deviceName,
          if (ageAttested) "ageAttested": true,
          if (guidelinesAccepted) "guidelinesAccepted": true,
          if (totpCode != null) "totpCode": totpCode,
        },
      );

      final data = res.data!;
      return _sessionFromJson(data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> resendOtp(String challengeId) async {
    try {
      await _dio.post("$_authV1Base/resend-otp", data: {"challengeId": challengeId});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> cancelChallenge(String challengeId) async {
    try {
      await _dio.post("$_authV1Base/cancel-challenge", data: {"challengeId": challengeId});
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<AuthSessionResponse> refresh({
    required String refreshToken,
    required String deviceName,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        "$_authV1Base/refresh-token",
        data: {
          "refreshToken": refreshToken,
          "deviceName": deviceName,
        },
      );
      return _sessionFromJson(res.data!);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  @override
  Future<void> logout({
    required String refreshToken,
    required String deviceName,
  }) async {
    try {
      await _dio.post(
        "$_authV1Base/logout",
        data: {
          "refreshToken": refreshToken,
          "deviceName": deviceName,
        },
      );
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) {
        throw _mapDioError(e);
      }
    }
  }

  @override
  Future<void> logoutAll({required String deviceName}) async {
    try {
      await _dio.post("$_authV1Base/logout-all", data: {"deviceName": deviceName});
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) {
        throw _mapDioError(e);
      }
    }
  }

  AuthSessionResponse _sessionFromJson(Map<String, dynamic> data) {
    final user = data["user"] as Map;
    final prefs = (data["preferences"] as Map?)?.cast<String, dynamic>() ?? {};
    return AuthSessionResponse(
      accessToken: data["accessToken"] as String,
      refreshToken: data["refreshToken"] as String,
      expiresInSeconds: (data["expiresInSeconds"] as num).toInt(),
      onboardingCompleted: data["onboardingCompleted"] as bool? ?? false,
      preferences: prefs,
      user: SessionUserDto(
        id: user["id"] as String,
        email: user["email"] as String? ?? "",
        phone: user["phone"] as String?,
        avatarUrl: user["avatarUrl"] as String?,
        username: user["username"] as String?,
        bio: user["bio"] as String?,
        gender: (user["gender"] ?? user["sex"]) as String?,
      ),
    );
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
