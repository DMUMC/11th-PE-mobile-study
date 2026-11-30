import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../core/session/session_guard.dart';
import '../core/utils/map_bounded.dart';
import '../core/utils/safe_notify.dart';
import '../data/models/favorite_models.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import 'auth_view_model.dart';
import 'load_phase.dart';

/// 내 즐겨찾기 화면. 즐겨찾기(MovieLog)를 조회한 뒤 movieId로 TMDB 정보를 보충한다.
/// 사용자별 즐겨찾기 상태와 TMDB 공개 영화 정보는 서로 다른 곳에 둔다.
class FavoritesViewModel extends ChangeNotifier with SafeNotify {
  FavoritesViewModel({
    required this.favoriteApi,
    required this.tmdbApi,
    required this.sessionGuard,
    required this.accountId,
    this.auth,
    this.enrichmentConcurrency = 5,
  });

  final FavoriteApiService favoriteApi;
  final TmdbMovieService tmdbApi;
  final SessionGuard sessionGuard;
  final String accountId;
  final AuthViewModel? auth;
  final int enrichmentConcurrency;

  LoadPhase phase = LoadPhase.idle;
  List<FavoriteListItem> items = const [];
  String? errorMessage;
  int _refreshGeneration = 0;

  /// 한 카드만 다시 조회하는 중인 movieId
  final Set<int> retryingMovieIds = {};

  bool _isCurrent(int sessionGeneration, int refreshGeneration) =>
      sessionGuard.isCurrent(sessionGeneration, accountId) &&
      refreshGeneration == _refreshGeneration &&
      !isDisposed;

  /// 목록 다시 조회 → 영화 정보를 최대 [enrichmentConcurrency]개씩 보충.
  /// [showLoading]이 false면 기존 목록을 유지한 채 갱신한다. (상세에서 돌아왔을 때)
  Future<void> refresh({bool showLoading = true}) async {
    final sessionGeneration = sessionGuard.generation;
    if (!sessionGuard.isCurrent(sessionGeneration, accountId) || isDisposed) {
      return;
    }
    final refreshGeneration = ++_refreshGeneration;
    if (showLoading || phase != LoadPhase.ready) phase = LoadPhase.loading;
    errorMessage = null;
    notifyIfAlive();
    try {
      final favorites = await favoriteApi.fetchMyFavorites();
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      final enriched = await mapBounded(
        favorites,
        enrichmentConcurrency,
        _enrich,
      );
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      items = enriched;
      phase = items.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } catch (error) {
      if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
      if (error is DioException && isSessionExpiredCode(apiErrorCode(error))) {
        await auth?.expireSession();
        return;
      }
      // 목록 전체 조회 실패 (영화 한 건 실패와 다르다)
      phase = LoadPhase.error;
      errorMessage = '내 즐겨찾기 목록을 불러오지 못했습니다.';
    } finally {
      if (_isCurrent(sessionGeneration, refreshGeneration)) notifyIfAlive();
    }
  }

  /// 한 건 실패가 목록 전체를 비우지 않도록 실패를 결과로 바꾼다.
  Future<FavoriteListItem> _enrich(FavoriteResponseDto favorite) async {
    try {
      final TmdbMovieDto? movie = await tmdbApi.findMovieById(favorite.movieId);
      if (movie == null) {
        return FavoriteListItem(
          favorite: favorite,
          errorMessage: 'TMDB에서 영화 정보를 찾지 못했습니다.',
        );
      }
      return FavoriteListItem(favorite: favorite, movie: movie);
    } catch (_) {
      return FavoriteListItem(
        favorite: favorite,
        errorMessage: '영화 정보를 불러오지 못했습니다.',
      );
    }
  }

  /// 영화 정보를 못 가져온 카드 하나만 다시 조회한다.
  Future<void> retryMovie(int movieId) async {
    final sessionGeneration = sessionGuard.generation;
    final refreshGeneration = _refreshGeneration;
    final index = items.indexWhere((item) => item.favorite.movieId == movieId);
    if (index < 0 || retryingMovieIds.contains(movieId)) return;
    retryingMovieIds.add(movieId);
    notifyIfAlive();
    final updated = await _enrich(items[index].favorite);
    if (!_isCurrent(sessionGeneration, refreshGeneration)) return;
    retryingMovieIds.remove(movieId);
    items = [
      for (final item in items)
        item.favorite.movieId == movieId ? updated : item,
    ];
    notifyIfAlive();
  }
}
