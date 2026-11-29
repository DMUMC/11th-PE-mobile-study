import 'dart:async';

import 'package:dio/dio.dart';
import 'package:vector_week01/models/movie.dart';
import 'package:vector_week01/week09/session.dart';
import 'package:vector_week01/week09/movie_page.dart';
import 'package:vector_week01/week09/favorite_api_service.dart';
import 'package:vector_week01/week09/movie_record_api_service.dart';

class MemoryTokens implements TokenStorage {
  String? value;
  MemoryTokens([this.value]);
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async {
    value = token;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

AuthViewModel signedIn() {
  return AuthViewModel(Dio(), Dio(), MemoryTokens('test-only'))
    ..status = AuthStatus.loggedIn
    ..token = 'test-only'
    ..member = {
      'id': 1,
      'nickname': 'Vector',
      'email': 'movie@example.com',
      'createdAt': '2026-10-10T00:00:00Z',
    };
}

Movie demoMovie(int id) {
  final source = movies[(id - 1).abs() % movies.length];
  return Movie(
    id: '$id',
    title: source.title,
    year: source.year,
    genres: source.genres,
    minutes: source.minutes,
    rating: source.rating,
    image: source.image,
    synopsis: source.synopsis,
  );
}

class DemoMovies implements PagedMovieService {
  final calls = <({int page, int? genreId, String? query})>[];
  final failedIds = <int>{};
  bool failFirst = false, failNext = false, empty = false;
  Future<MoviePage> Function(int page, int? genre, String? query)? respond;
  @override
  Future<MoviePage> fetchPage({
    required int page,
    int? genreId,
    String? query,
  }) async {
    calls.add((page: page, genreId: genreId, query: query));
    if (respond != null) return respond!(page, genreId, query);
    if (failFirst || (page > 1 && failNext)) {
      throw const ApiFailure('NETWORK', '테스트 연결 오류');
    }
    if (empty || query == '없는영화') {
      return MoviePage(movies: const [], page: page, totalPages: 0);
    }
    return MoviePage(
      movies: [demoMovie(page * 2 - 1), demoMovie(page * 2)],
      page: page,
      totalPages: 2,
    );
  }

  @override
  Future<Movie> fetchMovie(int movieId) async {
    if (failedIds.contains(movieId)) {
      throw const ApiFailure('TMDB', '영화 정보 조회 실패');
    }
    return demoMovie(movieId);
  }
}

class DemoFavorites implements FavoriteGateway {
  final Set<int> ids = {1, 2};
  bool fail = false;
  Completer<List<FavoriteResponseDto>>? pending;
  @override
  Future<List<FavoriteResponseDto>> list() async {
    if (pending != null) return pending!.future;
    if (fail) throw const ApiFailure('NETWORK', '네트워크 연결을 확인해주세요.');
    return ids.map(FavoriteResponseDto.new).toList();
  }

  @override
  Future<bool> check(int id) async => ids.contains(id);
  @override
  Future<void> add(int id) async {
    ids.add(id);
  }

  @override
  Future<void> remove(int id) async {
    ids.remove(id);
  }
}

class DemoRecords implements RecordGateway {
  final DemoFavorites favorites;
  DemoRecords(this.favorites);
  ApiFailure? failure;
  Completer<void>? pending;
  MovieRecordRequest? last;
  @override
  Future<RatingDto> save(
    MovieRecordRequest request, {
    required bool alreadyFavorite,
  }) async {
    last = request;
    if (pending != null) await pending!.future;
    if (failure != null) throw failure!;
    if (request.addToFavorites) favorites.ids.add(request.movieId);
    return RatingDto(
      id: 42,
      movieId: request.movieId,
      score: request.score,
      comment: request.comment,
    );
  }

  @override
  Future<RatingDto> update(
    RatingDto current,
    int score,
    String? comment,
  ) async => RatingDto(
    id: current.id,
    movieId: current.movieId,
    score: score,
    comment: comment,
  );
}
