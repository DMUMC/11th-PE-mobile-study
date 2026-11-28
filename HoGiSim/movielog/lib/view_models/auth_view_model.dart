import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/network/auth_interceptor.dart';
import '../core/storage/token_storage.dart';
import '../data/models/login_models.dart';
import '../data/models/member_info.dart';
import '../data/models/rating_dto.dart';
import '../data/models/rating_with_movie.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/auth_api_service.dart';
import '../data/services/member_api_service.dart';

enum AuthStatus {
  initializing,
  checkFailed,
  signedOut,
  signingIn,
  signedIn,
  clearing,
}

enum MemberLoadStatus { idle, loading, success, error }

class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._storage, this._authApi, this._memberApi);

  final TokenStorage _storage;
  final AuthApiService _authApi;
  final MemberApiService _memberApi;
  final _ratings = <int, RatingWithMovie>{};

  AuthStatus status = AuthStatus.initializing;
  MemberLoadStatus memberStatus = MemberLoadStatus.idle;
  MemberInfo? member;
  String? message;
  String? memberError;
  String? loginError;
  String? _token;
  int _version = 0;
  bool _restoring = false;
  bool _clearPending = false;
  bool _expiredNotice = false;
  bool _disposed = false;

  int get sessionVersion => _version;
  bool get canStartOver => _token != null && !_clearPending;
  AuthSession get session => (token: _token, version: _version);
  bool isCurrent(int version) =>
      !_disposed && status == AuthStatus.signedIn && version == _version;
  List<RatingWithMovie> get ratings =>
      List.unmodifiable(_ratings.values.toList().reversed);

  Future<void> restoreSession() async {
    if (_disposed || _restoring || status == AuthStatus.clearing) return;
    if (status != AuthStatus.initializing && status != AuthStatus.checkFailed) {
      return;
    }
    if (_clearPending) return _clearSession();

    _restoring = true;
    final version = _version;
    status = AuthStatus.initializing;
    message = null;
    notifyListeners();
    try {
      final token = await _storage.readAccessToken();
      if (_disposed || version != _version) return;
      if (token == null || token.trim().isEmpty) {
        status = AuthStatus.signedOut;
      } else {
        _token = token;
        final restoredMember = await _memberApi.fetchMe();
        if (_disposed || version != _version) return;
        member = restoredMember;
        memberStatus = MemberLoadStatus.success;
        status = AuthStatus.signedIn;
      }
    } catch (_) {
      if (_disposed || version != _version) return;
      status = AuthStatus.checkFailed;
      message = '로그인 상태를 확인하지 못했습니다. 다시 시도해 주세요.';
    } finally {
      _restoring = false;
      if (!_disposed && version == _version) notifyListeners();
    }
  }

  Future<bool> login(LoginRequest request) async {
    if (_disposed || status != AuthStatus.signedOut) return false;
    final version = ++_version;
    loginError = null;
    status = AuthStatus.signingIn;
    notifyListeners();
    try {
      final result = await _authApi.login(request);
      if (_disposed || version != _version) return false;
      try {
        await _storage.writeAccessToken(result.accessToken);
      } catch (_) {
        if (!_disposed && version == _version) {
          loginError = '기기에 로그인 정보를 저장하지 못했습니다. 다시 시도해 주세요.';
          await _clearSession();
        }
        return false;
      }
      if (_disposed || version != _version) return false;
      _token = result.accessToken;
      status = AuthStatus.signedIn;
      return true;
    } catch (error) {
      if (_disposed || version != _version) return false;
      status = AuthStatus.signedOut;
      loginError = apiErrorMessage(error) ?? '로그인 요청에 실패했습니다. 연결을 확인해 주세요.';
      return false;
    } finally {
      if (!_disposed && version == _version) notifyListeners();
    }
  }

  Future<void> loadMember() async {
    final version = _version;
    if (!isCurrent(version) ||
        memberStatus == MemberLoadStatus.loading ||
        memberStatus == MemberLoadStatus.success) {
      return;
    }
    memberStatus = MemberLoadStatus.loading;
    memberError = null;
    notifyListeners();
    try {
      final result = await _memberApi.fetchMe();
      if (!isCurrent(version)) return;
      member = result;
      memberStatus = MemberLoadStatus.success;
    } catch (error) {
      if (!isCurrent(version)) return;
      memberStatus = MemberLoadStatus.error;
      memberError = apiErrorMessage(error) ?? '내 정보를 불러오지 못했습니다.';
    }
    if (isCurrent(version)) notifyListeners();
  }

  Future<void> updateNickname(String nickname) async {
    final version = _version;
    if (!isCurrent(version)) return;
    final updated = await _memberApi.updateNickname(nickname);
    if (!isCurrent(version)) return;
    member = updated;
    memberStatus = MemberLoadStatus.success;
    notifyListeners();
  }

  void storeRating(int version, RatingDto rating, {TmdbMovieDto? movie}) {
    if (!isCurrent(version)) return;
    _ratings[rating.ratingId] = RatingWithMovie(
      rating: rating,
      movie: movie?.id == rating.movieId
          ? movie
          : _ratings[rating.ratingId]?.movie,
    );
    notifyListeners();
  }

  void removeRating(int version, int ratingId) {
    if (isCurrent(version) && _ratings.remove(ratingId) != null) {
      notifyListeners();
    }
  }

  Future<void> expireSession(int version) async {
    if (_disposed || version != _version || _token == null) return;
    _expiredNotice = true;
    await _clearSession();
  }

  bool consumeSessionExpired() {
    final expired = _expiredNotice;
    _expiredNotice = false;
    return expired;
  }

  Future<void> logout() async {
    if (status == AuthStatus.signingIn) return;
    _expiredNotice = false;
    loginError = null;
    await _clearSession();
  }

  Future<void> _clearSession() async {
    if (_disposed || status == AuthStatus.clearing) return;
    final version = ++_version;
    _token = null;
    _ratings.clear();
    member = null;
    memberStatus = MemberLoadStatus.idle;
    memberError = null;
    status = AuthStatus.clearing;
    _clearPending = true;
    notifyListeners();
    try {
      await _storage.deleteAccessToken();
      if (_disposed || version != _version) return;
      _clearPending = false;
      status = AuthStatus.signedOut;
    } catch (_) {
      if (_disposed || version != _version) return;
      status = AuthStatus.checkFailed;
      message = '기기에서 로그인 정보를 삭제하지 못했습니다. 다시 시도해 주세요.';
    }
    if (!_disposed && version == _version) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _version++;
    _token = null;
    super.dispose();
  }
}
