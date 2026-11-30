import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../data/models/movie_record.dart';
import '../data/models/rating_dto.dart';
import '../data/models/rating_request.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/movie_record_api_service.dart';
import '../data/services/rating_api_service.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../data/services/tmdb_movie_service.dart';
import 'movie_load_status.dart';

class MovieDetailViewModel extends ChangeNotifier {
  MovieDetailViewModel(
    this._service,
    this.movieId,
    this._ratingService,
    this._recordService, {
    this.movie,
  });

  final RatingApiService _ratingService;
  final MovieRecordApiService _recordService;
  bool _savingRating = false;

  Future<RatingDto> createRating({
    required int score,
    String? comment,
    required bool useMovieRecord,
    required bool addToFavorites,
  }) async {
    if (_disposed || _savingRating) {
      throw StateError('평점 등록 요청을 실행할 수 없습니다.');
    }
    _savingRating = true;
    try {
      final request = CreateRatingRequest(
        movieId: movieId,
        score: score,
        comment: comment,
      );
      if (useMovieRecord) {
        final record = await _recordService.create(
          CreateMovieRecordRequest(request, addToFavorites: addToFavorites),
        );
        return record.rating;
      }
      return await _ratingService.createRating(request);
    } finally {
      _savingRating = false;
    }
  }

  final TmdbMovieService _service;
  final int movieId;
  TmdbMovieDto? movie;
  List<TmdbGenreDto> genres = const [];
  MovieLoadStatus status = MovieLoadStatus.idle;
  String? message;
  bool _disposed = false;
  final _token = CancelToken();

  Future<void> load() async {
    if (_disposed || status == MovieLoadStatus.loading) return;
    status = MovieLoadStatus.loading;
    notifyListeners();
    try {
      final loaded =
          movie ?? await _service.fetchMovie(movieId, cancelToken: _token);
      final loadedGenres = await _service.fetchGenres(cancelToken: _token);
      if (_disposed) return;
      movie = loaded;
      genres = loadedGenres;
      status = MovieLoadStatus.success;
    } catch (error) {
      if (_disposed) return;
      if (movie != null) {
        status = MovieLoadStatus.success;
      } else {
        status = MovieLoadStatus.error;
        message = movieLoadMessage(error);
      }
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _token.cancel();
    super.dispose();
  }
}
