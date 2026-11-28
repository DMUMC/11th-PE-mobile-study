class LoginRequest {
  const LoginRequest({required this.email, required this.password});
  final String email;
  final String password;

  Map<String, dynamic> toJson() => {
    'email': email.trim(),
    'password': password,
  };
}

class LoginResult {
  const LoginResult({required this.nickname, required this.accessToken});
  final String nickname;
  final String accessToken;

  factory LoginResult.fromJson(Object? data) {
    if (data
        case {
          'nickname': final String nickname,
          'accessToken': final String token,
        }
        when token.isNotEmpty) {
      return LoginResult(nickname: nickname, accessToken: token);
    }
    throw const FormatException('로그인 응답 형식이 올바르지 않습니다.');
  }
}
