class MemberInfo {
  const MemberInfo({
    required this.email,
    required this.nickname,
    required this.createdAt,
  });
  final String email;
  final String nickname;
  final DateTime createdAt;

  factory MemberInfo.fromJson(Object? data) {
    if (data case {
      'email': final String email,
      'nickname': final String nickname,
      'createdAt': final String createdAt,
    }) {
      return MemberInfo(
        email: email,
        nickname: nickname,
        createdAt: DateTime.parse(createdAt),
      );
    }
    throw const FormatException('회원 정보 응답 형식이 올바르지 않습니다.');
  }
}
