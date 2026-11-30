import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/core/network/auth_interceptor.dart';
import 'package:movielog/core/session/auth_session_bridge.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/core/storage/token_storage.dart';
import 'package:movielog/core/utils/map_bounded.dart';
import 'package:movielog/data/models/favorite_models.dart';
import 'package:movielog/data/models/rating_dto.dart';
import 'package:movielog/data/models/rating_request.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/models/tmdb_movie_page.dart';
import 'package:movielog/data/services/auth_api_service.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/member_api_service.dart';
import 'package:movielog/data/services/rating_api_service.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/movie_detail_view_model.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/view_models/session_ratings_store.dart';

DioException apiError(int status, String code) {
  final options = RequestOptions(path: '/');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: {'isSuccess': false, 'code': code, 'message': code, 'result': null},
    ),
  );
}

DioException networkError() => DioException(
  requestOptions: RequestOptions(path: '/'),
  type: DioExceptionType.connectionError,
);

TmdbMovieDto movie(int id) =>
    TmdbMovieDto.fromJson({'id': id, 'title': '영화 $id'});

TmdbMoviePageDto page(int number, List<int> ids, {int totalPages = 3}) =>
    TmdbMoviePageDto(
      page: number,
      results: ids.map(movie).toList(),
      totalPages: totalPages,
      totalResults: totalPages * 20,
    );

/// 응답 시점을 테스트에서 조절할 수 있는 TMDB Service
class FakeTmdb implements TmdbMovieService {
  final discoverCalls = <({int page, List<int>? genreIds})>[];
  final searchCalls = <({int page, String query})>[];
  final pending = <Completer<TmdbMoviePageDto>>[];
  Set<int> failingMovieIds = {};
  int detailCalls = 0;

  Future<TmdbMoviePageDto> _next() {
    final completer = Completer<TmdbMoviePageDto>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<TmdbMoviePageDto> discoverMovies({
    required int page,
    List<int>? genreIds,
  }) {
    discoverCalls.add((page: page, genreIds: genreIds));
    return _next();
  }

  @override
  Future<TmdbMoviePageDto> searchMovies({
    required int page,
    required String query,
  }) {
    searchCalls.add((page: page, query: query));
    return _next();
  }

  @override
  Future<TmdbMovieDto?> findMovieById(int movieId) async {
    detailCalls++;
    if (failingMovieIds.contains(movieId)) throw networkError();
    return movie(movieId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeFavoriteApi implements FavoriteApiService {
  bool serverFavorite = false;
  Object? addError;
  Object? deleteError;
  Object? checkError;
  List<FavoriteResponseDto> favorites = [];
  Object? listError;
  Object? recordError;
  final recordBodies = <Map<String, dynamic>>[];
  int addCalls = 0;

  @override
  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async {
    if (checkError != null) throw checkError!;
    return FavoriteCheckDto(movieId: movieId, isFavorite: serverFavorite);
  }

  @override
  Future<FavoriteResponseDto> addFavorite({required int movieId}) async {
    addCalls++;
    if (addError != null) throw addError!;
    serverFavorite = true;
    return fav(1, movieId);
  }

  @override
  Future<void> deleteFavorite({required int movieId}) async {
    if (deleteError != null) throw deleteError!;
    serverFavorite = false;
  }

  @override
  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    if (listError != null) throw listError!;
    return favorites;
  }

  @override
  Future<MovieRecordResult> createMovieRecord(
    CreateMovieRecordRequest request,
  ) async {
    if (recordError != null) throw recordError!;
    recordBodies.add(request.toJson());
    return MovieRecordResult(
      rating: RatingDto.fromJson({
        'ratingId': 9,
        'movieId': request.movieId,
        'score': request.score,
        'comment': request.comment,
        'createdAt': '2026-11-29T10:00:00.000Z',
      }),
      favorite: request.addToFavorites ? fav(5, request.movieId) : null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

FavoriteResponseDto fav(int id, int movieId) => FavoriteResponseDto(
  favoriteId: id,
  movieId: movieId,
  createdAt: DateTime.utc(2026, 11, 29),
);

void main() {
  group('AuthInterceptor v8 보호 경로', () {
    bool p(String path, String method) => AuthInterceptor.isProtected(
      Uri.parse('https://workbook.devnoco.com$path'),
      method,
    );

    test('즐겨찾기는 정해진 method만 보호한다', () {
      expect(p('/v8/favorites', 'GET'), isTrue);
      expect(p('/v8/favorites', 'POST'), isTrue);
      expect(p('/v8/favorites/550', 'GET'), isTrue);
      expect(p('/v8/favorites/550', 'DELETE'), isTrue);
      expect(p('/v8/favorites/0', 'GET'), isFalse);
      expect(p('/v8/movie-records', 'POST'), isTrue);
    });

    test('v7 경로·공개 API·TMDB에는 붙이지 않는다', () {
      expect(p('/v7/members/me', 'GET'), isFalse);
      expect(p('/v8/members/me', 'GET'), isTrue);
      expect(p('/v8/members/1/ratings', 'GET'), isFalse);
      expect(
        AuthInterceptor.isProtected(
          Uri.parse('https://api.themoviedb.org/v8/favorites'),
          'GET',
        ),
        isFalse,
      );
    });
  });

  group('SessionGuard / AuthSessionBridge', () {
    test('같은 email로 다시 로그인해도 새 세션, 닉네임 변경은 그대로', () {
      final signals = ChangeNotifier();
      var version = 1;
      String? email = 'a@b.com';
      final bridge = AuthSessionBridge(
        authSignals: signals,
        sessionVersion: () => version,
        verifiedEmail: () => email,
      );
      final guard = bridge.guard;
      final first = guard.generation;
      expect(guard.isCurrent(first, 'a@b.com'), isTrue);

      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      signals.notifyListeners(); // 닉네임 변경 같은 알림
      expect(guard.generation, first);

      version = 2; // 로그아웃 후 같은 계정으로 다시 로그인
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      signals.notifyListeners();
      expect(guard.isCurrent(first, 'a@b.com'), isFalse);
      expect(guard.accountId, 'a@b.com');

      email = null;
      version = 3; // 로그아웃
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      signals.notifyListeners();
      expect(guard.accountId, isNull);
      bridge.dispose();
    });
  });

  test('mapBounded: 순서 유지, 동시 요청 수 제한', () async {
    var running = 0;
    var maxRunning = 0;
    final result = await mapBounded(List.generate(12, (i) => i), 5, (i) async {
      running++;
      maxRunning = running > maxRunning ? running : maxRunning;
      await Future<void>.delayed(const Duration(milliseconds: 1));
      running--;
      return i * 10;
    });
    expect(result, List.generate(12, (i) => i * 10));
    expect(maxRunning, 5);
  });

  group('PagedMoviesViewModel', () {
    late FakeTmdb tmdb;
    late PagedMoviesViewModel vm;

    setUp(() {
      tmdb = FakeTmdb();
      vm = PagedMoviesViewModel(tmdbApi: tmdb);
    });

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('더 보기: 중복 movieId는 빼고 이어 붙이고, 마지막 page에서 멈춘다', () async {
      final first = vm.loadInitial();
      tmdb.pending.last.complete(page(1, [1, 2, 3], totalPages: 2));
      await first;
      expect(vm.phase, LoadPhase.ready);
      expect(vm.nextPage, 2);

      final more = vm.loadNextPage();
      expect(vm.isLoadingMore, isTrue);
      expect(vm.movies.length, 3); // 요청 중에도 기존 카드 유지
      tmdb.pending.last.complete(page(2, [3, 4], totalPages: 2));
      await more;
      expect(vm.movies.map((m) => m.id), [1, 2, 3, 4]);
      expect(vm.hasMore, isFalse);

      await vm.loadNextPage(); // 끝이면 요청하지 않는다
      expect(tmdb.discoverCalls.length, 2);
    });

    test('다음 page 실패: 목록과 nextPage 유지 → 같은 page 재요청', () async {
      final first = vm.loadInitial();
      tmdb.pending.last.complete(page(1, [1, 2]));
      await first;

      final more = vm.loadNextPage();
      tmdb.pending.last.completeError(networkError());
      await more;
      expect(vm.loadMoreError, isNotNull);
      expect(vm.nextPage, 2);
      expect(vm.movies.length, 2);

      final retry = vm.loadNextPage();
      expect(tmdb.discoverCalls.last.page, 2);
      tmdb.pending.last.complete(page(2, [5]));
      await retry;
      expect(vm.loadMoreError, isNull);
      expect(vm.nextPage, 3);
    });

    test('장르 변경: 이전 장르의 늦은 응답은 버리고 상태를 초기화한다', () async {
      final first = vm.loadInitial(genreIds: [28]);
      final oldRequest = tmdb.pending.last;
      final second = vm.loadInitial(genreIds: [35, 18]);
      expect(tmdb.discoverCalls.last.genreIds, [18, 35]);

      tmdb.pending.last.complete(page(1, [100]));
      await second;
      oldRequest.complete(page(1, [1, 2, 3])); // 늦게 도착한 이전 장르
      await first;
      await settle();
      expect(vm.movies.map((m) => m.id), [100]);
    });

    test('total_pages가 500보다 커도 500에서 멈춘다', () async {
      final first = vm.loadInitial();
      tmdb.pending.last.complete(page(1, [1], totalPages: 9999));
      await first;
      expect(vm.totalPages, PagedMoviesViewModel.maxTmdbPage);
    });

    test('검색: 결과 없음은 empty, 새 검색어는 page 1부터', () async {
      final a = vm.loadInitial(query: '  없는영화  ');
      expect(tmdb.searchCalls.last, (page: 1, query: '없는영화'));
      tmdb.pending.last.complete(page(1, [], totalPages: 0));
      await a;
      expect(vm.phase, LoadPhase.empty);

      final b = vm.loadInitial(query: '어벤져스');
      expect(vm.movies, isEmpty);
      expect(tmdb.searchCalls.last.page, 1);
      tmdb.pending.last.completeError(networkError());
      await b;
      expect(vm.phase, LoadPhase.error);
      expect(vm.errorMessage, '검색 결과를 불러오지 못했습니다.');
    });
  });

  group('FavoriteDetailViewModel', () {
    late SessionGuard guard;
    late FakeFavoriteApi api;
    late FavoriteDetailViewModel vm;

    setUp(() async {
      guard = SessionGuard()..startSession('a@b.com');
      api = FakeFavoriteApi();
      vm = FavoriteDetailViewModel(
        movieId: 550,
        favoriteApi: api,
        sessionGuard: guard,
        accountId: 'a@b.com',
      );
      await vm.load();
    });

    test('등록·해제 성공 후에만 아이콘이 바뀐다', () async {
      expect(vm.hasLoadedStatus, isTrue);
      expect(vm.isFavorite, isFalse);
      await vm.toggle();
      expect(vm.isFavorite, isTrue);
      await vm.toggle();
      expect(vm.isFavorite, isFalse);
    });

    test('네트워크 실패면 이전 상태 유지 + 실패 문구', () async {
      api.addError = networkError();
      await vm.toggle();
      expect(vm.isFavorite, isFalse);
      expect(vm.errorMessage, '즐겨찾기 등록에 실패했습니다.');
      expect(vm.isSaving, isFalse);
    });

    test('FAVORITE409_1이면 다시 POST하지 않고 여부 GET으로 맞춘다', () async {
      api
        ..addError = apiError(409, 'FAVORITE409_1')
        ..serverFavorite = true;
      await vm.toggle();
      expect(vm.isFavorite, isTrue);
      expect(vm.errorMessage, isNull);
      expect(api.addCalls, 1);
    });

    test('다른 세션으로 바뀐 뒤 도착한 응답은 반영하지 않는다', () async {
      final pending = vm.toggle();
      guard
        ..invalidate()
        ..startSession('b@b.com');
      await pending;
      expect(vm.isFavorite, isFalse);
    });
  });

  group('FavoritesViewModel', () {
    late SessionGuard guard;
    late FakeFavoriteApi api;
    late FakeTmdb tmdb;

    setUp(() {
      guard = SessionGuard()..startSession('a@b.com');
      api = FakeFavoriteApi();
      tmdb = FakeTmdb();
    });

    FavoritesViewModel create() => FavoritesViewModel(
      favoriteApi: api,
      tmdbApi: tmdb,
      sessionGuard: guard,
      accountId: 'a@b.com',
    );

    test('빈 목록은 empty, 전체 실패는 error', () async {
      final vm = create();
      await vm.refresh();
      expect(vm.phase, LoadPhase.empty);

      api.listError = networkError();
      await vm.refresh();
      expect(vm.phase, LoadPhase.error);
    });

    test('영화 정보 한 건 실패는 그 카드만 placeholder, 재조회로 복구', () async {
      api.favorites = [fav(1, 550), fav(2, 680), fav(3, 13)];
      tmdb.failingMovieIds = {680};
      final vm = create();
      await vm.refresh();
      expect(vm.phase, LoadPhase.ready);
      expect(vm.items.map((i) => i.hasMovie), [true, false, true]);

      tmdb.failingMovieIds = {};
      await vm.retryMovie(680);
      expect(vm.items.every((i) => i.hasMovie), isTrue);
    });

    test('계정이 바뀌면 이전 계정 목록을 반영하지 않는다', () async {
      api.favorites = [fav(1, 550)];
      final vm = create();
      guard
        ..invalidate()
        ..startSession('b@b.com');
      await vm.refresh();
      expect(vm.phase, LoadPhase.idle);
      expect(vm.items, isEmpty);
    });
  });

  group('(Challenge) 평점 + 즐겨찾기 통합 저장', () {
    test('movie-records body와 409 처리', () async {
      final api = FakeFavoriteApi();
      final auth = _signedInAuth();
      final vm = MovieDetailViewModel(
        _NoopRatingApi(),
        auth,
        _store(),
        movie(550),
        favoriteApi: api,
      );
      await vm.saveMovieRecord(
        score: 3,
        comment: '예시 후기',
        addToFavorites: true,
      );
      expect(vm.submitStatus, SubmitStatus.success);
      expect(api.recordBodies.single, {
        'movieId': 550,
        'score': 3,
        'comment': '예시 후기',
        'addToFavorites': true,
      });

      api.recordError = apiError(409, 'FAVORITE409_1');
      await vm.saveMovieRecord(score: 4, addToFavorites: true);
      expect(vm.submitStatus, SubmitStatus.error);
      expect(vm.closeDialogOnError, isTrue); // Dialog 닫고 Snackbar

      api.recordError = apiError(400, 'COMMON400');
      await vm.saveMovieRecord(score: 4, addToFavorites: false);
      expect(vm.closeDialogOnError, isFalse); // Dialog 유지, 입력 보존
    });
  });
}

// ── (Challenge 테스트용) 로그인된 AuthViewModel과 평점 저장소 ──
class _NoopRatingApi implements RatingApiService {
  @override
  Future<RatingDto> createRating(CreateRatingRequest request) async =>
      throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopAuthApi implements AuthApiService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoopMemberApi implements MemberApiService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryTokenStorage implements TokenStorage {
  String? token;

  @override
  Future<void> saveAccessToken(String value) async => token = value;

  @override
  Future<String?> readAccessToken() async => token;

  @override
  Future<void> deleteAccessToken() async => token = null;
}

/// sessionVersion만 쓰므로 로그인 API 없이 만든다.
AuthViewModel _signedInAuth() =>
    AuthViewModel(_NoopAuthApi(), _NoopMemberApi(), _MemoryTokenStorage());

SessionRatingsStore _store() => SessionRatingsStore();
