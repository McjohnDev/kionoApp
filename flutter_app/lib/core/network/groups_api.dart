import 'package:dio/dio.dart';
import 'package:riverpod/riverpod.dart';

import 'api_exception.dart';
import 'auth_api.dart';

class FellowshipGroup {
  FellowshipGroup({
    required this.id,
    required this.name,
    required this.creatorId,
    required this.visibility,
    required this.createdAt,
    this.description,
    this.memberCount = 0,
    this.isMember = false,
    this.myRole,
    this.inviteCode,
  });

  final String id;
  final String name;
  final String creatorId;
  final String visibility;
  final String createdAt;
  final String? description;
  final int memberCount;
  final bool isMember;
  final String? myRole;
  final String? inviteCode;
}

class GroupsApi {
  GroupsApi(this._dio);

  final Dio _dio;

  static const String _base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:4000',
  );

  static const String _groupsBase = '$_base/api/v1/groups';

  Future<({List<FellowshipGroup> mine, List<FellowshipGroup> discover})> listGroups() async {
    try {
      final res = await _dio.get(_groupsBase);
      final data = res.data as Map<String, dynamic>;
      final mine = (data['mine'] as List).cast<Map<String, dynamic>>();
      final discover = (data['discover'] as List).cast<Map<String, dynamic>>();
      return (
        mine: mine.map(_fromJson).toList(),
        discover: discover.map(_fromJson).toList(),
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<FellowshipGroup> getGroup(String id) async {
    try {
      final res = await _dio.get('$_groupsBase/$id');
      return _fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<FellowshipGroup> createGroup({
    required String name,
    String? description,
    String visibility = 'public',
  }) async {
    try {
      final res = await _dio.post(_groupsBase, data: {
        'name': name,
        if (description != null) 'description': description,
        'visibility': visibility,
      });
      return _fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<FellowshipGroup> joinGroup(String id, {String? inviteCode}) async {
    try {
      final res = await _dio.post('$_groupsBase/$id/join', data: {
        if (inviteCode != null) 'inviteCode': inviteCode,
      });
      return _fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<FellowshipGroup> joinGroupByCode(String code) async {
    try {
      final res = await _dio.post('$_groupsBase/join-by-code', data: {'code': code});
      return _fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<FellowshipGroup> regenerateInviteCode(String id) async {
    try {
      final res = await _dio.post('$_groupsBase/$id/regenerate-invite');
      return _fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> leaveGroup(String id) async {
    try {
      await _dio.delete('$_groupsBase/$id/leave');
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  FellowshipGroup _fromJson(Map<String, dynamic> j) {
    return FellowshipGroup(
      id: j['id'] as String,
      name: j['name'] as String,
      creatorId: j['creatorId'] as String,
      visibility: (j['visibility'] as String?) ?? 'public',
      createdAt: j['createdAt'] as String,
      description: j['description'] as String?,
      memberCount: (j['memberCount'] as num?)?.toInt() ?? 0,
      isMember: j['isMember'] as bool? ?? false,
      myRole: j['myRole'] as String?,
      inviteCode: j['inviteCode'] as String?,
    );
  }

  Exception _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final message = (data is Map ? data['message'] : null) as String? ?? e.message ?? 'Groups error';
    final code = (data is Map ? data['error'] : null) as String?;
    return ApiException(message: message, statusCode: status, code: code);
  }
}

final groupsApiProvider = Provider<GroupsApi>((ref) {
  return GroupsApi(ref.read(dioProvider));
});
