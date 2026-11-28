import 'package:flutter/foundation.dart';

import '../core/map_bounded.dart';
import '../core/network/api_error.dart';
import '../core/session_guard.dart';
import '../data/models/favorite_dto.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import 'auth_view_model.dart';
import 'movie_load_status.dart';

typedef FavoriteListItem = ({FavoriteDto favorite, TmdbMovieDto? movie});

class FavoritesViewModel extends ChangeNotifier {
  FavoritesViewModel(this._api, this._tmdb, this._auth)
    : _session = SessionGuard(_auth) {
    _auth.addListener(_onSessionChange);
  }

  final FavoriteApiService _api;
  final TmdbMovieService _tmdb;
  final AuthViewModel _auth;
  final SessionGuard _session;
  List<FavoriteListItem> _items = const [];
  final _retrying = <int>{};
  List<FavoriteListItem> get items => _session.isCurrent ? _items : const [];
  MovieLoadStatus status = MovieLoadStatus.idle;
  String? message;
  int _generation = 0;

  Future<void> refresh() async {
    if (!_session.isCurrent) return;
    final generation = ++_generation;
    status = MovieLoadStatus.loading;
    message = null;
    _items = const [];
    _retrying.clear();
    notifyListeners();
    try {
      final favorites = await _api.fetchMine(cancelToken: _session.cancelToken);
      if (!_current(generation)) return;
      final details = <int, Future<TmdbMovieDto?>>{};
      final result = await mapBounded<FavoriteDto, FavoriteListItem>(
        favorites,
        (favorite) async {
          TmdbMovieDto? movie;
          if (_current(generation)) {
            movie = await details.putIfAbsent(
              favorite.movieId,
              () => _fetchMovie(favorite.movieId),
            );
          }
          return (favorite: favorite, movie: movie);
        },
      );
      if (!_current(generation)) return;
      _items = List.unmodifiable(result);
      status = _items.isEmpty ? MovieLoadStatus.empty : MovieLoadStatus.success;
    } catch (error) {
      if (!_current(generation)) return;
      status = MovieLoadStatus.error;
      message = apiErrorMessage(error) ?? '즐겨찾기 목록을 불러오지 못했습니다.';
    }
    if (_current(generation)) notifyListeners();
  }

  bool isRetryingMovie(int movieId) => _retrying.contains(movieId);

  Future<void> retryMovie(int movieId) async {
    if (!_session.isCurrent ||
        status != MovieLoadStatus.success ||
        !_retrying.add(movieId)) {
      return;
    }
    final generation = _generation;
    notifyListeners();
    final movie = await _fetchMovie(movieId);
    if (!_current(generation)) return;
    _retrying.remove(movieId);
    if (movie != null) {
      _items = List.unmodifiable([
        for (final item in _items)
          if (item.favorite.movieId == movieId)
            (favorite: item.favorite, movie: movie)
          else
            item,
      ]);
    }
    notifyListeners();
  }

  Future<TmdbMovieDto?> _fetchMovie(int movieId) async {
    try {
      final movie = await _tmdb.fetchMovie(
        movieId,
        cancelToken: _session.cancelToken,
      );
      return movie.id == movieId ? movie : null;
    } catch (_) {
      return null;
    }
  }

  bool _current(int generation) =>
      _session.isCurrent && generation == _generation;

  void _onSessionChange() {
    if (_session.isCurrent || _session.cancelToken.isCancelled) return;
    _session.cancel();
    _items = const [];
    _retrying.clear();
    status = MovieLoadStatus.idle;
    message = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _auth.removeListener(_onSessionChange);
    _session.cancel();
    super.dispose();
  }
}
