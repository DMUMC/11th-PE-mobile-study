import 'package:flutter/foundation.dart';

import '../models/movie.dart';
import 'movie_page.dart';

class PagedMoviesViewModel extends ChangeNotifier {
  final PagedMovieService service;
  PagedMoviesViewModel(this.service);
  List<Movie> items = [];
  int page = 0, totalPages = 0, generation = 0;
  int? genreId;
  String? query;
  bool loadingFirst = false,
      loadingNext = false,
      started = false,
      _disposed = false;
  String? error, nextError;
  bool get hasMore => page > 0 && page < totalPages;
  Future<void> reset({int? genreId, String? query, bool fetch = true}) async {
    ++generation;
    this.genreId = genreId;
    this.query = query?.trim();
    items = [];
    page = 0;
    totalPages = 0;
    error = null;
    nextError = null;
    loadingFirst = false;
    loadingNext = false;
    started = fetch;
    notifyListeners();
    if (fetch && (query == null || this.query!.isNotEmpty)) await _load(1);
  }

  Future<void> retry() => _load(1);
  Future<void> loadNextPage() async {
    if (!hasMore || loadingFirst || loadingNext) return;
    await _load(page + 1);
  }

  Future<void> _load(int requestedPage) async {
    if (_disposed || loadingFirst || loadingNext) return;
    final g = generation;
    if (requestedPage == 1) {
      loadingFirst = true;
      error = null;
    } else {
      loadingNext = true;
      nextError = null;
    }
    notifyListeners();
    try {
      final value = await service.fetchPage(
        page: requestedPage,
        genreId: genreId,
        query: query,
      );
      if (_disposed || g != generation) return;
      final seen = items.map((e) => e.id).toSet();
      items = [...items, ...value.movies.where((m) => seen.add(m.id))];
      page = value.page;
      totalPages = value.totalPages;
    } catch (_) {
      if (_disposed || g != generation) return;
      if (requestedPage == 1) {
        error = '영화를 불러오지 못했어요.';
      } else {
        nextError = '다음 페이지를 불러오지 못했어요. 다시 시도해주세요.';
      }
    } finally {
      if (!_disposed && g == generation) {
        loadingFirst = false;
        loadingNext = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++generation;
    super.dispose();
  }
}
