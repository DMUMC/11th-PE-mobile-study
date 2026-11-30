import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session_guard.dart';
import '../data/services/favorite_api_service.dart';
import 'auth_view_model.dart';

class FavoriteDetailViewModel extends ChangeNotifier {
  FavoriteDetailViewModel(this._service, this._auth, this.movieId)
    : _session = SessionGuard(_auth) {
    _auth.addListener(_onSessionChange);
  }

  final FavoriteApiService _service;
  final AuthViewModel _auth;
  final SessionGuard _session;
  final int movieId;
  bool? _selected;
  bool isBusy = false;
  bool _needsCheck = false;
  bool? get isFavorite => _session.isCurrent ? _selected : null;

  Future<String?> refresh() async {
    if (!_session.isCurrent || isBusy) return null;
    isBusy = true;
    notifyListeners();
    try {
      await _readStatus();
      return null;
    } catch (error) {
      return _message(error);
    } finally {
      _finish();
    }
  }

  Future<String?> toggle() async {
    if (!_session.isCurrent || isBusy) return null;
    final previous = _selected;
    if (previous == null || _needsCheck) return refresh();
    isBusy = true;
    notifyListeners();
    try {
      if (previous) {
        await _service.remove(movieId, cancelToken: _session.cancelToken);
      } else {
        await _service.create(movieId, cancelToken: _session.cancelToken);
      }
      if (!_session.isCurrent) return null;
      _selected = !previous;
      return _changedMessage(!previous);
    } catch (error) {
      if (!_session.isCurrent) return null;
      final code = apiErrorCode(error);
      final status = error is DioException ? error.response?.statusCode : null;
      final reconcile =
          (code == 'FAVORITE409_1' && status == 409) ||
          (code == 'FAVORITE404_1' && status == 404) ||
          (error is DioException && error.response == null);
      if (reconcile) {
        _needsCheck = true;
        try {
          await _readStatus();
          if (!_session.isCurrent) return null;
          if (_selected != previous) return _changedMessage(_selected!);
        } catch (_) {
          // The next tap checks the server before trying another write.
        }
      }
      return _message(error);
    } finally {
      _finish();
    }
  }

  Future<void> _readStatus() async {
    final selected = await _service.isFavorite(
      movieId,
      cancelToken: _session.cancelToken,
    );
    if (!_session.isCurrent) return;
    _selected = selected;
    _needsCheck = false;
  }

  String? _message(Object error) => _session.isCurrent
      ? apiErrorMessage(error) ?? '즐겨찾기 상태를 확인하지 못했습니다. 다시 시도해 주세요.'
      : null;

  String _changedMessage(bool selected) =>
      selected ? '즐겨찾기에 추가했습니다.' : '즐겨찾기에서 삭제했습니다.';

  void _finish() {
    if (!_session.isCurrent) return;
    isBusy = false;
    notifyListeners();
  }

  void _onSessionChange() {
    if (_session.isCurrent || _session.cancelToken.isCancelled) return;
    _session.cancel();
    _selected = null;
    isBusy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onSessionChange);
    _session.cancel();
    super.dispose();
  }
}
