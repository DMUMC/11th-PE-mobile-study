import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/models/tmdb_movie_page.dart';
import '../data/services/tmdb_movie_service.dart';
import 'load_phase.dart';

/// TMDB Discover/Search를 page 단위로 불러온다. ("더 보기")
/// 영화 목록과 검색 화면이 각각 별도 인스턴스를 쓴다.
///
/// - 처음 로딩([phase] loading)과 다음 page 로딩([isLoadingMore])을 구분한다.
/// - 다음 page가 실패해도 기존 목록과 [nextPage]를 유지해 같은 page를 다시 요청한다.
/// - 장르·검색어가 바뀌면 [_requestGeneration]을 올려 이전 조건의 늦은 응답을 버린다.
class PagedMoviesViewModel extends ChangeNotifier with SafeNotify {
  PagedMoviesViewModel({required this.tmdbApi});

  final TmdbMovieService tmdbApi;

  /// TMDB가 허용하는 마지막 page
  static const maxTmdbPage = 500;

  LoadPhase phase = LoadPhase.idle;
  final List<TmdbMovieDto> movies = [];
  int nextPage = 1;
  int totalPages = 1;
  bool isLoadingMore = false;
  String? errorMessage;
  String? loadMoreError;

  int _requestGeneration = 0;

  /// 현재 조건. 장르는 5주차 다중 선택(OR)을 그대로 쓴다.
  ({List<int>? genreIds, String query}) _condition = (
    genreIds: null,
    query: '',
  );

  bool get hasMore => nextPage <= totalPages;
  List<int>? get genreIds => _condition.genreIds;
  String get query => _condition.query;

  /// 조건을 바꿔 첫 page부터 다시 불러온다. 목록·page·추가 로딩 상태를 모두 초기화한다.
  Future<void> loadInitial({List<int>? genreIds, String query = ''}) async {
    if (isDisposed) return;
    final normalized = genreIds == null || genreIds.isEmpty
        ? null
        : List<int>.unmodifiable(genreIds.toSet().toList()..sort());
    _condition = (genreIds: normalized, query: query.trim());
    final generation = ++_requestGeneration;
    phase = LoadPhase.loading;
    errorMessage = null;
    loadMoreError = null;
    isLoadingMore = false;
    movies.clear();
    nextPage = 1;
    totalPages = 1;
    notifyIfAlive();
    try {
      final page = await _fetchPage(1, _condition);
      if (generation != _requestGeneration || isDisposed) return;
      _applyFirstPage(page);
    } catch (_) {
      if (generation != _requestGeneration || isDisposed) return;
      phase = LoadPhase.error;
      errorMessage = _condition.query.isEmpty
          ? '영화 목록을 불러오지 못했습니다.'
          : '검색 결과를 불러오지 못했습니다.';
    } finally {
      if (generation == _requestGeneration && !isDisposed) notifyIfAlive();
    }
  }

  /// 같은 조건으로 첫 page부터 다시 (당겨서 새로고침·재시도)
  Future<void> refresh() =>
      loadInitial(genreIds: _condition.genreIds, query: _condition.query);

  /// 다음 page. 실패해도 nextPage를 올리지 않아 같은 page를 다시 요청할 수 있다.
  Future<void> loadNextPage() async {
    if (isDisposed || isLoadingMore || !hasMore || phase != LoadPhase.ready) {
      return;
    }
    final generation = _requestGeneration;
    final pageToLoad = nextPage;
    isLoadingMore = true;
    loadMoreError = null;
    notifyIfAlive();
    try {
      final page = await _fetchPage(pageToLoad, _condition);
      if (generation != _requestGeneration || isDisposed) return;
      _appendPage(page);
    } catch (_) {
      if (generation != _requestGeneration || isDisposed) return;
      loadMoreError = '다음 페이지를 불러오지 못했습니다. 같은 페이지를 다시 요청합니다.';
    } finally {
      if (generation == _requestGeneration && !isDisposed) {
        isLoadingMore = false;
        notifyIfAlive();
      }
    }
  }

  Future<TmdbMoviePageDto> _fetchPage(
    int page,
    ({List<int>? genreIds, String query}) condition,
  ) async {
    final result = condition.query.isNotEmpty
        ? await tmdbApi.searchMovies(page: page, query: condition.query)
        : await tmdbApi.discoverMovies(
            page: page,
            genreIds: condition.genreIds,
          );
    if (result.page != page || result.totalPages < 0) {
      throw const FormatException('TMDB page metadata is inconsistent.');
    }
    return result;
  }

  void _applyFirstPage(TmdbMoviePageDto page) {
    movies
      ..clear()
      ..addAll(_dedupe(page.results));
    totalPages = _capPages(page.totalPages);
    nextPage = page.page + 1;
    phase = movies.isEmpty ? LoadPhase.empty : LoadPhase.ready;
  }

  void _appendPage(TmdbMoviePageDto page) {
    movies.addAll(_dedupe(page.results));
    totalPages = _capPages(page.totalPages);
    nextPage = page.page + 1; // 성공했을 때만 다음 page로 넘어간다.
  }

  /// total_pages가 500보다 커도 501은 요청하지 않는다.
  int _capPages(int total) => total > maxTmdbPage ? maxTmdbPage : total;

  /// TMDB는 page가 바뀌어도 같은 영화를 다시 줄 수 있으므로 movieId로 중복을 뺀다.
  List<TmdbMovieDto> _dedupe(List<TmdbMovieDto> incoming) {
    final seen = movies.map((movie) => movie.id).toSet();
    return incoming.where((movie) => seen.add(movie.id)).toList();
  }
}
