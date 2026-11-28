import 'package:flutter/foundation.dart';

import '../data/genre_preference_store.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../data/services/tmdb_movie_service.dart';
import 'paged_movies_view_model.dart';

class MovieListViewModel extends PagedMoviesViewModel {
  MovieListViewModel(
    this._service, {
    GenrePreferenceStore? preferenceStore,
    this._initialGenres,
  }) : _store = preferenceStore ?? SharedPreferencesGenreStore();

  final TmdbMovieService _service;
  final GenrePreferenceStore _store;
  final List<int>? _initialGenres;
  List<TmdbGenreDto> _genres = const [];
  List<int>? _selectedGenreIds;
  List<TmdbGenreDto> get genres => _genres;
  List<int>? get selectedGenreIds => _selectedGenreIds;
  String sortOrder = 'popular';
  bool _disposed = false;
  bool _loaded = false;
  Future<void> _preferenceWrites = Future.value();

  List<TmdbMovieDto> get sortedMovies {
    final result = [...movies];
    switch (sortOrder) {
      case 'rating':
        result.sort((a, b) => b.voteAverage.compareTo(a.voteAverage));
      case 'title':
        result.sort((a, b) => a.title.compareTo(b.title));
      case 'latest':
        result.sort(
          (a, b) => (b.releaseDate ?? '').compareTo(a.releaseDate ?? ''),
        );
      default:
        break;
    }
    return result;
  }

  Future<void> loadInitial() async {
    if (_disposed || _loaded) return;
    _loaded = true;
    await loadFirst((page, token) async {
      if (page == 1) {
        var ids = _initialGenres;
        try {
          ids ??= (await _store.readGenres())
              .map(int.tryParse)
              .whereType<int>()
              .toList();
          final sort = await _store.readSortOrder();
          if (token.isCancelled) throw token.cancelError!;
          if (['popular', 'rating', 'title', 'latest'].contains(sort)) {
            sortOrder = sort;
          }
        } catch (_) {
          if (token.isCancelled) throw token.cancelError!;
        }
        final genres = await _service.fetchGenres(cancelToken: token);
        if (token.isCancelled) throw token.cancelError!;
        _genres = List.unmodifiable(genres);
        _selectedGenreIds = _validated(ids);
      }
      return _service.discoverMovies(
        page: page,
        genreIds: _selectedGenreIds,
        cancelToken: token,
      );
    });
  }

  Future<void> refresh() async {
    if (_disposed || isBusy) return;
    if (_genres.isEmpty) {
      await retry();
    } else {
      await _discover(_selectedGenreIds, keepPrevious: true);
    }
  }

  Future<void> selectGenres(List<int>? ids) async {
    if (_disposed || _genres.isEmpty) return;
    final next = _validated(ids);
    if (listEquals(next, _selectedGenreIds)) return;
    _selectedGenreIds = next;
    final request = _discover(next);
    final save = _preferenceWrites = _preferenceWrites.then((_) async {
      try {
        await _store.writeGenres(next?.map((id) => '$id').toList() ?? []);
      } catch (_) {}
    });
    await Future.wait([request, save]);
  }

  List<int>? _validated(List<int>? ids) {
    final unique =
        (ids ?? const <int>[])
            .where((id) => _genres.any((genre) => genre.id == id))
            .toSet()
            .toList()
          ..sort();
    return unique.isEmpty ? null : List.unmodifiable(unique);
  }

  Future<void> _discover(List<int>? ids, {bool keepPrevious = false}) =>
      loadFirst(
        (page, token) => _service.discoverMovies(
          page: page,
          genreIds: ids,
          cancelToken: token,
        ),
        keepPrevious: keepPrevious,
      );

  Future<void> changeSort(String value) async {
    if (_disposed ||
        !['popular', 'rating', 'title', 'latest'].contains(value)) {
      return;
    }
    sortOrder = value;
    notifyListeners();
    _preferenceWrites = _preferenceWrites.then((_) async {
      try {
        await _store.writeSortOrder(value);
      } catch (_) {}
    });
    await _preferenceWrites;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
