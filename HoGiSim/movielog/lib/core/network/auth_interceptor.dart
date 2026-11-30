import 'package:dio/dio.dart';

import 'api_error.dart';
import 'movie_log_client.dart';

typedef AuthSession = ({String? token, int version});

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._session, this._expire);

  final AuthSession Function() _session;
  final void Function(int version) _expire;
  static const _versionKey = 'movielog.sessionVersion';

  bool _isProtected(RequestOptions options) {
    final uri = options.uri;
    if (uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.origin != movieLogOrigin ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    final movieFavorite = RegExp(r'^/v8/favorites/[1-9]\d*$')
        .hasMatch(uri.path);
    final rating = RegExp(r'^/v8/ratings/[1-9]\d*$').hasMatch(uri.path);
    return switch (options.method) {
      'GET' =>
        uri.path == '/v8/members/me' ||
            uri.path == '/v8/favorites' ||
            movieFavorite,
      'POST' =>
        uri.path == '/v8/ratings' ||
            uri.path == '/v8/favorites' ||
            uri.path == '/v8/movie-records',
      'PATCH' => uri.path == '/v8/members/me' || rating,
      'DELETE' => rating || movieFavorite,
      _ => false,
    };
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers.removeWhere(
      (name, _) => name.toLowerCase() == 'authorization',
    );
    options.extra.remove(_versionKey);
    if (!_isProtected(options)) return handler.next(options);

    final session = _session();
    final token = session.token;
    if (token == null) {
      return handler.reject(_cancelled(options));
    }
    options.extra[_versionKey] = session.version;
    options.followRedirects = false;
    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final version = response.requestOptions.extra[_versionKey];
    if (version is int && version != _session().version) {
      return handler.reject(_cancelled(response.requestOptions));
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final version = err.requestOptions.extra[_versionKey];
    if (version is int) {
      if (version != _session().version) {
        return handler.reject(_cancelled(err.requestOptions));
      }
      if (isSessionError(err)) {
        _expire(version);
      }
    }
    handler.next(err);
  }

  DioException _cancelled(RequestOptions options) =>
      DioException(requestOptions: options, type: DioExceptionType.cancel);
}
