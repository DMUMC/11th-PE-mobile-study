import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/member_info.dart';

class MemberApiService {
  MemberApiService(this._authDio);
  final Dio _authDio;
  static const _path = '/v8/members/me';

  Future<MemberInfo> fetchMe() async => _parse(await _authDio.get(_path));

  Future<MemberInfo> updateNickname(String nickname) async =>
      _parse(await _authDio.patch(_path, data: {'nickname': nickname}));

  MemberInfo _parse(Response<dynamic> response) {
    final result = CommonResponse.requireSuccess(
      response,
      200,
      MemberInfo.fromJson,
    ).result;
    if (result == null) throw const FormatException('회원 정보가 없습니다.');
    return result;
  }
}
