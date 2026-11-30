import 'package:dio/dio.dart';

import '../view_models/auth_view_model.dart';

class SessionGuard {
  SessionGuard(this._auth) : _version = _auth.sessionVersion;

  final AuthViewModel _auth;
  final int _version;
  final cancelToken = CancelToken();

  bool get isCurrent => !cancelToken.isCancelled && _auth.isCurrent(_version);

  void cancel() => cancelToken.cancel();
}
