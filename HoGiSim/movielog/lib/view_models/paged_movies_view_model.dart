import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../data/models/tmdb_movie_page.dart';
import 'movie_load_status.dart';

typedef FetchMoviePage = Future<TmdbMoviePageDto> Function(
  int page,
  CancelToken token,
);

class PagedMoviesViewModel extends ChangeNotifier {
  List<TmdbMovieDto> _movies = const [];
  List<TmdbMovieDto> get movies => _movies;
  MovieLoadStatus status = MovieLoadStatus.idle;
  String? message;
  String? pageError;
  bool isLoadingMore = false;
  bool isRefreshing = false;
  bool showingPreviousResults = false;
  int failureVersion = 0;
  bool get isBusy => status == MovieLoadStatus.loading || isRefreshing;

  int _generation = 0;
  int? _nextPage;
  FetchMoviePage? _fetch;
  CancelToken? _token;
  bool _disposed = false;

  bool get hasMore => _nextPage != null && !showingPreviousResults;

  Future<void> loadFirst(
    FetchMoviePage fetch, {
    bool keepPrevious = false,
  }) async {
    if (_disposed) return;
    final generation = ++_generation;
    _token?.cancel();
    final token = _token = CancelToken();
    _fetch = fetch;
    _nextPage = null;
    pageError = null;
    isLoadingMore = false;
    isRefreshing = keepPrevious && movies.isNotEmpty;
    showingPreviousResults = false;
    message = null;
    if (!isRefreshing) {
      _movies = const [];
      status = MovieLoadStatus.loading;
    }
    notifyListeners();

    try {
      final page = await fetch(1, token);
      if (!_current(generation)) return;
      _applyPage(1, page, const []);
    } catch (error) {
      if (!_current(generation)) return;
      message = movieLoadMessage(error);
      if (isRefreshing) {
        showingPreviousResults = true;
        failureVersion++;
      } else {
        status = MovieLoadStatus.error;
      }
    } finally {
      if (_current(generation)) {
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> retry() async {
    final fetch = _fetch;
    if (fetch != null && !isBusy) {
      await loadFirst(fetch, keepPrevious: showingPreviousResults);
    }
  }

  Future<void> loadNextPage() async {
    final number = _nextPage;
    final token = _token;
    final fetch = _fetch;
    if (_disposed ||
        isBusy ||
        isLoadingMore ||
        number == null ||
        token == null ||
        fetch == null) {
      return;
    }
    final generation = _generation;
    isLoadingMore = true;
    pageError = null;
    notifyListeners();
    try {
      final page = await fetch(number, token);
      if (!_current(generation)) return;
      _applyPage(number, page, _movies);
    } catch (error) {
      if (_current(generation)) pageError = movieLoadMessage(error);
    } finally {
      if (_current(generation)) {
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  void _applyPage(
    int number,
    TmdbMoviePageDto page,
    List<TmdbMovieDto> previous,
  ) {
    if (page.page != number) {
      throw const FormatException('영화 응답의 페이지가 일치하지 않습니다.');
    }
    final byId = {for (final movie in previous) movie.id: movie};
    for (final movie in page.results) {
      byId.putIfAbsent(movie.id, () => movie);
    }
    _movies = List.unmodifiable(byId.values);
    _nextPage =
        page.results.isNotEmpty && number < page.totalPages && number < 500
        ? number + 1
        : null;
    status = movies.isEmpty ? MovieLoadStatus.empty : MovieLoadStatus.success;
  }

  void clear() {
    if (_disposed) return;
    _generation++;
    _token?.cancel();
    _fetch = null;
    _nextPage = null;
    _movies = const [];
    status = MovieLoadStatus.idle;
    isRefreshing = false;
    isLoadingMore = false;
    showingPreviousResults = false;
    message = null;
    pageError = null;
    notifyListeners();
  }

  bool _current(int generation) => !_disposed && generation == _generation;

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _token?.cancel();
    super.dispose();
  }
}
