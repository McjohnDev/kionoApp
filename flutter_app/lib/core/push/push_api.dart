import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "../network/api_exception.dart";
import "../network/auth_api.dart";

class PushApi {
  PushApi(this._dio);

  final Dio _dio;

  static const String _base = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:4000",
  );

  Future<void> registerToken({
    required String token,
    required String platform,
  }) async {
    try {
      await _dio.post(
        "$_base/api/v1/push/register-token",
        data: {"token": token, "platform": platform},
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final message =
          (data is Map ? data["message"] : null) as String? ?? e.message ?? "Push registration failed";
      throw ApiException(message: message, statusCode: status);
    }
  }
}

final pushApiProvider = Provider<PushApi>((ref) {
  return PushApi(ref.read(dioProvider));
});
