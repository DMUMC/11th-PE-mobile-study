import 'package:flutter/foundation.dart';

import '../models/movie.dart';
import 'favorite_api_service.dart';
import 'movie_page.dart';
import 'session.dart';

class FavoriteItem {
  final int movieId;
  final Movie? movie;
  const FavoriteItem(this.movieId, this.movie);
}

class FavoritesViewModel extends ChangeNotifier {
  final FavoriteGateway api;
  final PagedMovieService movies;
  final AuthViewModel auth;
  FavoritesViewModel(this.api, this.movies, this.auth) {
    _epoch = auth.epoch;
    auth.addListener(_sessionChanged);
  }
  List<FavoriteItem> items = [];
  bool loading = false, _disposed = false;
  final Set<int> retrying = {};
  String? error;
  int generation = 0, _epoch = 0;
  bool _valid(int g, int e) =>
      !_disposed &&
      generation == g &&
      auth.epoch == e &&
      auth.status == AuthStatus.loggedIn;
  void _sessionChanged() {
    if (_epoch == auth.epoch && auth.status == AuthStatus.loggedIn) return;
    _epoch = auth.epoch;
    ++generation;
    items = [];
    loading = false;
    error = null;
    retrying.clear();
    notifyListeners();
  }

  Future<void> load() async {
    if (auth.status != AuthStatus.loggedIn) return;
    final g = ++generation, e = auth.epoch;
    loading = true;
    error = null;
    retrying.clear();
    notifyListeners();
    try {
      final values = await api.list();
      if (!_valid(g, e)) return;
      final ids = values.map((v) => v.movieId).toSet();
      final loaded = await Future.wait(
        ids.map((id) async {
          try {
            return FavoriteItem(id, await movies.fetchMovie(id));
          } catch (_) {
            return FavoriteItem(id, null);
          }
        }),
      );
      if (!_valid(g, e)) return;
      items = loaded;
    } catch (e2) {
      if (!_valid(g, e)) return;
      items = [];
      error = apiFailure(e2).message;
    } finally {
      if (_valid(g, e)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> retryMovie(int id) async {
    if (retrying.contains(id) || auth.status != AuthStatus.loggedIn) return;
    final g = generation, e = auth.epoch;
    retrying.add(id);
    notifyListeners();
    try {
      final movie = await movies.fetchMovie(id);
      if (_valid(g, e)) {
        items = [
          for (final item in items)
            item.movieId == id ? FavoriteItem(id, movie) : item,
        ];
      }
    } catch (_) {
      /* Keep the failed card and its retry action. */
    } finally {
      if (_valid(g, e)) {
        retrying.remove(id);
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++generation;
    auth.removeListener(_sessionChanged);
    super.dispose();
  }
}
