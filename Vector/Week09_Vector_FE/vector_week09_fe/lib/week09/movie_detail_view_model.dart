import 'package:flutter/foundation.dart';

import '../models/movie.dart';
import 'favorite_api_service.dart';
import 'movie_page.dart';
import 'movie_record_api_service.dart';
import 'session.dart';

class MovieDetailViewModel extends ChangeNotifier {
  final int movieId;
  final PagedMovieService movies;
  final FavoriteGateway favorites;
  final RecordGateway records;
  final AuthViewModel auth;
  MovieDetailViewModel(
    this.movieId,
    this.movies,
    this.favorites,
    this.records,
    this.auth,
  );
  Movie? movie;
  RatingDto? rating;
  bool loading = true, favorite = false, toggling = false, _disposed = false;
  String? error, favoriteError;
  int generation = 0;
  bool _valid(int g, int e) =>
      !_disposed &&
      generation == g &&
      auth.epoch == e &&
      auth.status == AuthStatus.loggedIn;
  Future<void> load() async {
    final g = ++generation, e = auth.epoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final value = await movies.fetchMovie(movieId);
      if (!_valid(g, e)) return;
      movie = value;
      await refreshFavorite();
    } catch (_) {
      if (_valid(g, e)) error = '영화 상세를 불러오지 못했어요.';
    } finally {
      if (_valid(g, e)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshFavorite() async {
    final g = generation, e = auth.epoch;
    try {
      final value = await favorites.check(movieId);
      if (_valid(g, e)) {
        favorite = value;
        favoriteError = null;
      }
    } catch (e2) {
      if (_valid(g, e)) favoriteError = apiFailure(e2).message;
    }
    if (_valid(g, e)) notifyListeners();
  }

  Future<void> toggleFavorite() async {
    if (toggling || favoriteError != null) return;
    final g = generation, e = auth.epoch;
    toggling = true;
    notifyListeners();
    try {
      if (favorite) {
        await favorites.remove(movieId);
      } else {
        await favorites.add(movieId);
      }
      if (_valid(g, e)) await refreshFavorite();
    } catch (e2) {
      if (_valid(g, e)) {
        favoriteError = apiFailure(e2).message;
        rethrow;
      }
    } finally {
      if (_valid(g, e)) {
        toggling = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveRating(
    int score,
    String? comment,
    bool addToFavorites,
  ) async {
    final g = generation, e = auth.epoch;
    final value = rating == null
        ? await records.save(
            MovieRecordRequest(
              movieId,
              score,
              comment,
              !favorite && addToFavorites,
            ),
            alreadyFavorite: favorite,
          )
        : await records.update(rating!, score, comment);
    if (_valid(g, e)) {
      rating = value;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++generation;
    super.dispose();
  }
}
