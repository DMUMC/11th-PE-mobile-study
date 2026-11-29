import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// 보호 API에만 `Authorization: Bearer {JWT}`를 붙인다.
/// 보호용 Client에만 등록하며, TMDB Client와 공개용 Client에는 등록하지 않는다.
/// 화면 이동·Snackbar 같은 UI 처리는 하지 않는다. (BuildContext를 모른다)
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._storage);

  static const _host = 'workbook.devnoco.com';
  static final _favoriteDetailPath = RegExp(r'^/v8/favorites/[1-9]\d*$');
  final TokenStorage _storage;

  /// host·path·method를 모두 확인해 다른 서버(TMDB, 이미지 URL 등)로 토큰이 새지 않게 한다.
  /// 로그인·회원가입·중복 확인·유저별 평점 조회는 보호 요청이 아니다.
  static bool isProtected(Uri uri, String method) {
    if (uri.host != _host) return false;
    final path = uri.path;
    final m = method.toUpperCase();

    // 8주차 보호 경로 (/v7 → /v8)
    final memberAndRatings =
        path == '/v8/members/me' ||
        path == '/v8/ratings' ||
        path.startsWith('/v8/ratings/');

    // 9주차: 즐겨찾기 등록(POST)·목록(GET) / 여부 조회(GET)·해제(DELETE)
    final favorites =
        (path == '/v8/favorites' && (m == 'GET' || m == 'POST')) ||
        (_favoriteDetailPath.hasMatch(path) && (m == 'GET' || m == 'DELETE'));

    // 영화 기록 저장 (Challenge)
    final movieRecord = path == '/v8/movie-records' && m == 'POST';

    return memberAndRatings || favorites || movieRecord;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers.remove('Authorization'); // 이전 요청의 토큰을 재사용하지 않는다.
    if (!isProtected(options.uri, options.method)) {
      handler.next(options);
      return;
    }
    try {
      final token = await _storage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } catch (_) {
      // 기기 저장소 실패는 서버 401과 다른 오류로 전달한다.
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: StateError('인증 저장소를 읽지 못했습니다.'),
        ),
      );
    }
  }
}
