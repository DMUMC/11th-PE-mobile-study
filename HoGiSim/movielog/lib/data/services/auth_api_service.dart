import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/login_models.dart';

class AuthApiService {
  AuthApiService(this._publicDio);
  final Dio _publicDio;

  Future<LoginResult> login(LoginRequest request) async {
    final response = await _publicDio.post(
      '/v7/auth/login',
      data: request.toJson(),
    );
    final result = CommonResponse.requireSuccess(
      response,
      200,
      LoginResult.fromJson,
    ).result;
    if (result == null) throw const FormatException('로그인 결과를 확인하지 못했습니다.');
    return result;
  }
}
