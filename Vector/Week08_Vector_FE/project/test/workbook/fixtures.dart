import 'dart:async';

import 'package:dio/dio.dart';
import 'package:vector_week01/workbook/core.dart';
import 'package:vector_week01/models/movie.dart';

class MemoryTokens implements TokenStorage {
  String? value;
  MemoryTokens([this.value]);
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class DemoAuth extends AuthViewModel {
  String mode = 'normal';
  DemoAuth() : super(Dio(), Dio(), MemoryTokens('fixture')) {
    status = AuthStatus.loggedIn;
    token = 'fixture';
    memberStatus = MemberStatus.loaded;
    member = {
      'id': 1,
      'nickname': 'Vector',
      'email': 'movie@example.com',
      'createdAt': '2026-10-10T00:00:00Z',
    };
  }
  @override
  Future<void> loadMember() async {
    memberStatus = mode == 'loading'
        ? MemberStatus.loading
        : mode == 'error'
        ? MemberStatus.error
        : MemberStatus.loaded;
    notifyListeners();
  }

  @override
  Future<void> updateNickname(String name) async {
    if (name.trim().runes.length < 2 || name.trim().runes.length > 12) {
      throw const ApiError('COMMON400', '닉네임은 2~12자로 입력해주세요.');
    }
    if (name == '중복') throw const ApiError('MEMBER409_1', '이미 사용 중입니다.');
    member = {...member!, 'nickname': name};
    notifyListeners();
  }
}

Movie sample(int id) {
  final m = movies[(id - 1).abs() % movies.length];
  return Movie(
    id: '$id',
    title: m.title,
    year: m.year,
    genres: m.genres,
    minutes: m.minutes,
    rating: m.rating,
    image: m.image,
    synopsis: m.synopsis,
  );
}

class DemoCatalog implements Catalog {
  final calls = <({int page, int? genre, String? query})>[];
  final failed = <int>{};
  bool failFirst = false, failNext = false;
  Future<MoviePage> Function(int, int?, String?)? respond;
  @override
  Future<MoviePage> page(int page, {int? genre, String? query}) async {
    calls.add((page: page, genre: genre, query: query));
    if (respond != null) return respond!(page, genre, query);
    if (failFirst || (page > 1 && failNext)) {
      throw const ApiError('NETWORK', '연결 오류');
    }
    if (query == '없는영화') return MoviePage(const [], page, 0);
    return MoviePage([sample(page * 2 - 1), sample(page * 2)], page, 2);
  }

  @override
  Future<Movie> movie(int id) async {
    if (failed.contains(id)) throw const ApiError('TMDB', '영화 정보 오류');
    return sample(id);
  }
}

class DemoApi implements MemberGateway {
  final ids = <int>{1, 2};
  List<RatingDto> rows = [const RatingDto(1, 1, 4, '인상적인 영화였어요.')];
  bool fail = false;
  ApiError? saveError;
  Completer<List<int>>? pending;
  @override
  Future<List<int>> favorites() async {
    if (pending != null) return pending!.future;
    if (fail) throw const ApiError('NETWORK', '네트워크 연결을 확인해주세요.');
    return ids.toList();
  }

  @override
  Future<bool> isFavorite(int id) async => ids.contains(id);
  @override
  Future<void> addFavorite(int id) async {
    ids.add(id);
  }

  @override
  Future<void> removeFavorite(int id) async {
    ids.remove(id);
  }

  @override
  Future<List<RatingDto>> ratings(int id) async => rows;
  @override
  Future<RatingDto> saveRating(
    int movieId,
    int score,
    String? comment, {
    required bool alreadyFavorite,
    required bool addToFavorites,
    required bool combined,
  }) async {
    if (saveError != null) throw saveError!;
    if (addToFavorites) ids.add(movieId);
    final r = RatingDto(42, movieId, score, comment);
    rows.add(r);
    return r;
  }

  @override
  Future<RatingDto> updateRating(
    RatingDto r,
    int score,
    String? comment,
  ) async {
    final value = RatingDto(r.id, r.movieId, score, comment);
    rows = [for (final old in rows) old.id == r.id ? value : old];
    return value;
  }

  @override
  Future<void> deleteRating(int id) async {
    rows.removeWhere((r) => r.id == id);
  }
}
