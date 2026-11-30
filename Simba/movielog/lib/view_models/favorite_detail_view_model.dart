import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/safe_notify.dart';
import '../data/services/favorite_api_service.dart';
import 'auth_view_model.dart';

/// 영화 상세의 즐겨찾기(북마크) 상태.
/// 서버 성공을 확인한 뒤에만 북마크를 바꾼다. (optimistic update 하지 않음)
class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel({
    required this.movieId,
    required this.favoriteApi,
    required this.sessionGuard,
    required this.accountId,
    this.auth,
  });

  /// TMDB 영화 ID. 즐겨찾기 경로에는 favoriteId가 아니라 이 값을 쓴다.
  final int movieId;
  final FavoriteApiService favoriteApi;
  final SessionGuard sessionGuard;
  final String accountId;

  /// AUTH401_2/3/4를 받으면 세션을 한 번 정리하기 위해 쓴다.
  final AuthViewModel? auth;

  bool isFavorite = false;
  bool hasLoadedStatus = false;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;

  ({int generation, bool ok}) _snapshot() {
    final generation = sessionGuard.generation;
    return (
      generation: generation,
      ok: sessionGuard.isCurrent(generation, accountId) && !isDisposed,
    );
  }

  bool _isCurrent(int generation) =>
      sessionGuard.isCurrent(generation, accountId) && !isDisposed;

  /// 보호 요청에서 세션 만료면 정리한다. 403·네트워크 실패로는 로그아웃하지 않는다.
  Future<bool> _expireIfNeeded(Object error) async {
    if (error is DioException && isSessionExpiredCode(apiErrorCode(error))) {
      await auth?.expireSession();
      return true;
    }
    return false;
  }

  Future<void> load() async {
    if (isLoading || isSaving) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      final result = await favoriteApi.checkFavorite(movieId: movieId);
      if (!_isCurrent(snap.generation)) return;
      isFavorite = result.isFavorite;
      hasLoadedStatus = true;
    } catch (error) {
      if (!_isCurrent(snap.generation)) return;
      if (await _expireIfNeeded(error)) return;
      errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (_isCurrent(snap.generation)) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  /// 요청 중에는 중복 탭을 막는다. timeout이어도 같은 POST를 자동으로 다시 보내지 않는다.
  Future<void> toggle() async {
    if (isSaving || isLoading || !hasLoadedStatus) return;
    final snap = _snapshot();
    if (!snap.ok) return;
    final before = isFavorite;
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      if (before) {
        await favoriteApi.deleteFavorite(movieId: movieId);
      } else {
        await favoriteApi.addFavorite(movieId: movieId);
      }
      if (!_isCurrent(snap.generation)) return;
      isFavorite = !before;
    } catch (error) {
      if (!_isCurrent(snap.generation)) return;
      if (await _expireIfNeeded(error)) return;
      final code = error is DioException ? apiErrorCode(error) : null;
      if (code == 'FAVORITE409_1' || code == 'FAVORITE404_1') {
        // 이미 등록(409) / 이미 해제(404): 서버의 현재 여부로 화면을 맞춘다.
        await _syncFromServer(snap.generation, before);
      } else {
        isFavorite = before; // 이전 버튼 상태 유지
        errorMessage = before ? '즐겨찾기 해제에 실패했습니다.' : '즐겨찾기 등록에 실패했습니다.';
      }
    } finally {
      if (_isCurrent(snap.generation)) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> _syncFromServer(int generation, bool before) async {
    try {
      final synced = await favoriteApi.checkFavorite(movieId: movieId);
      if (!_isCurrent(generation)) return;
      isFavorite = synced.isFavorite;
      errorMessage = null;
    } catch (_) {
      if (!_isCurrent(generation)) return;
      isFavorite = before;
      errorMessage = '서버 상태를 다시 확인하지 못했습니다.';
    }
  }

  /// (Challenge) 영화 기록 저장으로 즐겨찾기가 바뀐 뒤 서버 값으로 다시 맞춘다.
  Future<void> refreshFromServer() async {
    final snap = _snapshot();
    if (!snap.ok || isSaving) return;
    await _syncFromServer(snap.generation, isFavorite);
    if (_isCurrent(snap.generation)) {
      hasLoadedStatus = true;
      notifyIfAlive();
    }
  }
}
