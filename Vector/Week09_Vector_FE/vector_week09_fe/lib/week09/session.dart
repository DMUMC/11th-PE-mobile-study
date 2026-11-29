import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiFailure implements Exception {
  final String code, message;
  final int? status;
  const ApiFailure(this.code, this.message, [this.status]);
}

ApiFailure apiFailure(Object e) {
  if (e is ApiFailure) return e;
  if (e is DioException) {
    final data = e.response?.data;
    final info = data is Map
        ? (data['status'] is Map ? data['status'] as Map : data)
        : const {};
    return ApiFailure(
      info['code']?.toString() ?? 'NETWORK',
      info['message']?.toString() ?? '네트워크 연결을 확인하고 다시 시도해주세요.',
      e.response?.statusCode,
    );
  }
  return const ApiFailure('FORMAT', '응답을 읽지 못했습니다. 다시 시도해주세요.');
}

Object? unwrap(Response<dynamic> response) {
  final data = response.data;
  if (data is Map &&
      data['status'] is Map &&
      data['status']['isSuccess'] == false) {
    throw ApiFailure(
      data['status']['code']?.toString() ?? 'UNKNOWN',
      data['status']['message']?.toString() ?? '요청에 실패했습니다.',
    );
  }
  return data is Map && data.containsKey('result') ? data['result'] : data;
}

abstract interface class TokenStorage {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  const SecureTokenStorage();
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read() => _storage.read(key: 'movielog.accessToken');
  @override
  Future<void> write(String token) =>
      _storage.write(key: 'movielog.accessToken', value: token);
  @override
  Future<void> clear() => _storage.delete(key: 'movielog.accessToken');
}

enum AuthStatus {
  initializing,
  loggedOut,
  loggingIn,
  loggedIn,
  verificationFailed,
}

class AuthViewModel extends ChangeNotifier {
  final Dio publicDio, authDio;
  final TokenStorage storage;
  final String prefix;
  AuthViewModel(
    this.publicDio,
    this.authDio,
    this.storage, {
    this.prefix = '/v7',
  });
  AuthStatus status = AuthStatus.initializing;
  int epoch = 0;
  String? token, error;
  Map<String, dynamic>? member;
  bool expiredNotice = false;
  Future<void> _writes = Future.value();
  Future<void> _persist(Future<void> Function() action) {
    final next = _writes.then((_) => action());
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> restoreSession() async {
    final g = ++epoch;
    member = null;
    status = AuthStatus.initializing;
    error = null;
    notifyListeners();
    try {
      await _writes;
      final saved = await storage.read();
      if (g != epoch) return;
      token = saved;
      if (saved == null || saved.isEmpty) {
        status = AuthStatus.loggedOut;
      } else {
        final data = Map<String, dynamic>.from(
          unwrap(await authDio.get('$prefix/members/me')) as Map,
        );
        if (g != epoch) return;
        member = data;
        status = AuthStatus.loggedIn;
      }
    } catch (e) {
      if (g != epoch) return;
      error = apiFailure(e).message;
      status = AuthStatus.verificationFailed;
    }
    if (g == epoch) notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final g = ++epoch;
    member = null;
    token = null;
    status = AuthStatus.loggingIn;
    error = null;
    expiredNotice = false;
    notifyListeners();
    try {
      final data = unwrap(
        await publicDio.post(
          '$prefix/auth/login',
          data: {'email': email.trim(), 'password': password},
        ),
      ) as Map;
      final value = data['accessToken'] as String;
      if (g != epoch) return;
      await _persist(() async {
        if (g == epoch) await storage.write(value);
      });
      if (g != epoch) return;
      token = value;
      final info = Map<String, dynamic>.from(
        unwrap(await authDio.get('$prefix/members/me')) as Map,
      );
      if (g != epoch) return;
      member = info;
      status = AuthStatus.loggedIn;
    } catch (e) {
      if (g != epoch) return;
      error = apiFailure(e).message;
      // Retain a successfully issued token when GET me fails due to a transient error.
      status = token == null
          ? AuthStatus.loggedOut
          : AuthStatus.verificationFailed;
    }
    if (g == epoch) notifyListeners();
  }

  Future<void> logout({bool expired = false}) async {
    ++epoch;
    token = null;
    member = null;
    error = null;
    expiredNotice = expired;
    status = AuthStatus.loggedOut;
    notifyListeners();
    await _persist(storage.clear);
  }

  Future<void> expireForEpoch(int requestEpoch) async {
    if (requestEpoch != epoch || status == AuthStatus.loggedOut) return;
    await logout(expired: true);
  }

  bool consumeExpiry() {
    final result = expiredNotice;
    expiredNotice = false;
    return result;
  }
}

class AuthInterceptor extends Interceptor {
  final AuthViewModel auth;
  AuthInterceptor(this.auth);
  static const expiredCodes = {'AUTH401_2', 'AUTH401_3', 'AUTH401_4'};
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['epoch'] = auth.epoch;
    if (auth.token != null) {
      options.headers['Authorization'] = 'Bearer ${auth.token}';
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) async {
    final data = response.data;
    final info = data is Map
        ? (data['status'] is Map ? data['status'] as Map : data)
        : const {};
    if (expiredCodes.contains(info['code'])) {
      await auth.expireForEpoch(response.requestOptions.extra['epoch'] as int);
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (expiredCodes.contains(apiFailure(err).code)) {
      await auth.expireForEpoch(err.requestOptions.extra['epoch'] as int);
    }
    handler.next(err);
  }
}
