import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_week01/workbook/core.dart';

import 'fixtures.dart';

class Adapter implements HttpClientAdapter {
  final FutureOr<ResponseBody> Function(RequestOptions) reply;
  Adapter(this.reply);
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => reply(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody json(Object? data, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);
void main() {
  test('첫 페이지만 요청하고 다음 페이지 추가 후 마지막에서 멈춘다', () async {
    final api = DemoCatalog();
    final vm = PagedMoviesViewModel(api);
    await vm.reset();
    expect(api.calls.length, 1);
    expect(vm.items.length, 2);
    await vm.next();
    expect(vm.items.length, 4);
    expect(vm.hasMore, false);
    await vm.next();
    expect(api.calls.length, 2);
    vm.dispose();
  });
  test('다음 페이지 실패 시 기존 카드 유지·같은 페이지 재시도', () async {
    final api = DemoCatalog()..failNext = true;
    final vm = PagedMoviesViewModel(api);
    await vm.reset();
    await vm.next();
    expect(vm.items.length, 2);
    expect(vm.page, 1);
    api.failNext = false;
    await vm.next();
    expect(api.calls.map((e) => e.page), [1, 2, 2]);
    vm.dispose();
  });
  test('동시 더 보기 중복 요청 차단', () async {
    final api = DemoCatalog();
    final vm = PagedMoviesViewModel(api);
    await vm.reset();
    final p = Completer<MoviePage>();
    api.respond = (a, b, c) => p.future;
    final a = vm.next(), b = vm.next();
    expect(api.calls.length, 2);
    p.complete(MoviePage([sample(3)], 2, 2));
    await Future.wait([a, b]);
    vm.dispose();
  });
  test('이전 장르의 느린 응답 무시', () async {
    final p = Completer<MoviePage>();
    final api = DemoCatalog()
      ..respond = (page, genre, q) =>
          genre == 18 ? p.future : Future.value(MoviePage([sample(9)], 1, 1));
    final vm = PagedMoviesViewModel(api);
    final old = vm.reset(genre: 18);
    await vm.reset(genre: 28);
    p.complete(MoviePage([sample(1)], 1, 1));
    await old;
    expect(vm.items.single.id, '9');
    vm.dispose();
  });
  test('이전 검색어 응답 무시', () async {
    final p = Completer<MoviePage>();
    final api = DemoCatalog()
      ..respond = (a, b, q) =>
          q == 'old' ? p.future : Future.value(MoviePage([sample(8)], 1, 1));
    final vm = PagedMoviesViewModel(api);
    final old = vm.reset(query: 'old');
    await vm.reset(query: 'new');
    p.complete(MoviePage([sample(1)], 1, 1));
    await old;
    expect(vm.items.single.id, '8');
    vm.dispose();
  });
  test('빈 검색어는 요청하지 않는다', () async {
    final api = DemoCatalog();
    final vm = PagedMoviesViewModel(api);
    await vm.reset(query: '   ', fetch: false);
    expect(api.calls, isEmpty);
    vm.dispose();
  });
  test('페이지 간 중복 영화 ID 제거', () async {
    final api = DemoCatalog()
      ..respond = (p, g, q) async => MoviePage([sample(1), sample(1)], p, 2);
    final vm = PagedMoviesViewModel(api);
    await vm.reset();
    await vm.next();
    expect(vm.items.length, 1);
    vm.dispose();
  });
  test('dispose 후 도착한 응답 무시', () async {
    final p = Completer<MoviePage>();
    final api = DemoCatalog()..respond = (a, b, c) => p.future;
    final vm = PagedMoviesViewModel(api);
    final load = vm.reset();
    vm.dispose();
    p.complete(const MoviePage([], 1, 1));
    await load;
  });
  test('즐겨찾기 한 영화 조회 실패가 다른 카드에 영향 없음·개별 재시도', () async {
    final auth = DemoAuth(),
        api = DemoApi(),
        catalog = DemoCatalog()..failed.add(2);
    final vm = FavoritesViewModel(auth, api, catalog);
    await vm.load();
    expect(vm.items.length, 2);
    expect(vm.items.last.movie, isNull);
    catalog.failed.clear();
    await vm.retryMovie(2);
    expect(vm.items.last.movie, isNotNull);
    vm.dispose();
    auth.dispose();
  });
  test('로그아웃 즉시 즐겨찾기 삭제·이전 응답 무시', () async {
    final auth = DemoAuth(), api = DemoApi();
    final vm = FavoritesViewModel(auth, api, DemoCatalog());
    await vm.load();
    api.pending = Completer<List<int>>();
    final load = vm.load();
    await auth.logout();
    expect(vm.items, isEmpty);
    api.pending!.complete([3]);
    await load;
    expect(vm.items, isEmpty);
    vm.dispose();
    auth.dispose();
  });
  test('새 계정에 이전 즐겨찾기가 보이지 않는다', () async {
    final auth = DemoAuth(), api = DemoApi();
    final vm = FavoritesViewModel(auth, api, DemoCatalog());
    await vm.load();
    await auth.logout();
    auth.status = AuthStatus.loggedIn;
    auth.member = {'id': 2};
    api.ids.clear();
    await vm.load();
    expect(vm.items, isEmpty);
    vm.dispose();
    auth.dispose();
  });
  test('즐겨찾기 해제 뒤 재조회하면 카드 제거', () async {
    final auth = DemoAuth(), api = DemoApi();
    final vm = FavoritesViewModel(auth, api, DemoCatalog());
    await vm.load();
    await api.removeFavorite(1);
    await vm.load();
    expect(vm.items.any((i) => i.id == 1), false);
    vm.dispose();
    auth.dispose();
  });
  test('공개 로그인에는 Authorization 없이 토큰은 보안 저장소에 기록', () async {
    final pub = Dio(), secure = Dio(), tokens = MemoryTokens();
    final auth = AuthViewModel(pub, secure, tokens);
    pub.httpClientAdapter = Adapter((o) {
      expect(o.headers.containsKey('Authorization'), false);
      return json({
        'result': {'accessToken': 'test'},
      });
    });
    await auth.login('movie@example.com', 'password');
    expect(tokens.value, 'test');
    expect(auth.status, AuthStatus.loggedIn);
    auth.dispose();
  });
  test('토큰 복원은 GET me 성공 전 홈 진입을 막는다', () async {
    final pending = Completer<ResponseBody>();
    final secure = Dio(),
        auth = AuthViewModel(Dio(), secure, MemoryTokens('test'));
    secure.interceptors.add(AuthInterceptor(auth));
    secure.httpClientAdapter = Adapter((o) {
      expect(o.headers['Authorization'], 'Bearer test');
      return pending.future;
    });
    final load = auth.restore();
    await Future<void>.delayed(Duration.zero);
    expect(auth.status, AuthStatus.initializing);
    pending.complete(
      json({'id': 1, 'nickname': 'Vector', 'email': 'movie@example.com'}),
    );
    await load;
    expect(auth.status, AuthStatus.loggedIn);
    auth.dispose();
  });
  test('세션 확인 네트워크 오류는 토큰 유지·재시도 상태', () async {
    final secure = Dio(), tokens = MemoryTokens('test');
    final auth = AuthViewModel(Dio(), secure, tokens);
    secure.httpClientAdapter = Adapter(
      (o) => throw DioException(
        requestOptions: o,
        type: DioExceptionType.connectionError,
      ),
    );
    await auth.restore();
    expect(tokens.value, 'test');
    expect(auth.status, AuthStatus.verificationFailed);
    auth.dispose();
  });
  test('세션 만료는 generation당 한 번만 정리', () async {
    final auth = DemoAuth();
    final g = auth.generation;
    await Future.wait([auth.expire(g), auth.expire(g)]);
    expect(auth.generation, g + 1);
    expect(auth.consumeExpiry(), true);
    expect(auth.consumeExpiry(), false);
    auth.dispose();
  });
  test('이전 계정 401은 새 계정 로그아웃하지 않는다', () async {
    final auth = DemoAuth(), g = auth.generation;
    await auth.logout();
    auth.status = AuthStatus.loggedIn;
    auth.token = 'new';
    await auth.expire(g);
    expect(auth.status, AuthStatus.loggedIn);
    auth.dispose();
  });
  test('403·409·네트워크 실패는 세션 유지', () async {
    final auth = DemoAuth();
    auth.authDio.interceptors.add(AuthInterceptor(auth));
    final api = MemberApiService(auth.publicDio, auth.authDio);
    for (final status in [403, 409]) {
      auth.authDio.httpClientAdapter = Adapter(
        (o) => json({'code': 'DOMAIN', 'message': '거절'}, status),
      );
      await expectLater(api.favorites(), throwsA(isA<ApiError>()));
      expect(auth.status, AuthStatus.loggedIn);
    }
    auth.authDio.httpClientAdapter = Adapter(
      (o) => throw DioException(
        requestOptions: o,
        type: DioExceptionType.connectionError,
      ),
    );
    await expectLater(api.favorites(), throwsA(isA<ApiError>()));
    expect(auth.status, AuthStatus.loggedIn);
    auth.dispose();
  });
  test('즐겨찾기 요청은 Bearer만 사용·memberId 없음', () async {
    final auth = DemoAuth();
    auth.authDio.interceptors.add(AuthInterceptor(auth));
    final seen = <RequestOptions>[];
    auth.authDio.httpClientAdapter = Adapter((o) {
      seen.add(o);
      return json(
        o.path == '/v8/favorites' && o.method == 'GET'
            ? [
                {'movieId': 1},
              ]
            : {'favorite': true},
      );
    });
    final api = MemberApiService(auth.publicDio, auth.authDio);
    await api.favorites();
    await api.isFavorite(1);
    await api.addFavorite(1);
    await api.removeFavorite(1);
    for (final o in seen) {
      expect(o.headers['Authorization'], 'Bearer fixture');
      expect(o.queryParameters.containsKey('memberId'), false);
      expect(
        (o.data is Map ? o.data as Map : {}).containsKey('memberId'),
        false,
      );
    }
    auth.dispose();
  });
  test('통합 저장 boolean과 comment 전달·서버 Rating으로 갱신', () async {
    final dio = Dio();
    final calls = <RequestOptions>[];
    dio.httpClientAdapter = Adapter((o) {
      calls.add(o);
      final rating = {'id': 42, 'movieId': 1, 'score': 4};
      return json({
        'result': o.path.contains('movie-records')
            ? {'rating': rating, 'favorite': null}
            : rating,
      });
    });
    final api = MemberApiService(Dio(), dio);
    final r = await api.saveRating(
      1,
      5,
      ' 코멘트 ',
      alreadyFavorite: false,
      addToFavorites: false,
      combined: true,
    );
    expect(r.score, 4);
    expect(calls.last.path, '/v8/movie-records');
    expect(calls.last.data, {
      'movieId': 1,
      'score': 5,
      'comment': '코멘트',
      'addToFavorites': false,
    });
    await api.saveRating(
      1,
      5,
      null,
      alreadyFavorite: true,
      addToFavorites: false,
      combined: true,
    );
    expect(calls.last.path, '/v8/ratings');
    expect((calls.last.data as Map).containsKey('addToFavorites'), false);
  });
  test('8주차 평점 등록은 ratings 경로·수정은 PATCH·삭제는 DELETE', () async {
    final dio = Dio(), calls = <RequestOptions>[];
    dio.httpClientAdapter = Adapter((o) {
      calls.add(o);
      return json({'id': 1, 'movieId': 1, 'score': 5});
    });
    final api = MemberApiService(Dio(), dio);
    final r = await api.saveRating(
      1,
      5,
      null,
      alreadyFavorite: false,
      addToFavorites: false,
      combined: false,
    );
    expect(calls.last.path, '/v8/ratings');
    await api.updateRating(r, 4, '');
    expect(calls.last.method, 'PATCH');
    await api.deleteRating(r.id);
    expect(calls.last.method, 'DELETE');
  });
  test('닉네임 2~12자 검증·중복 오류 유지', () async {
    final auth = DemoAuth();
    await expectLater(auth.updateNickname('a'), throwsA(isA<ApiError>()));
    await expectLater(auth.updateNickname('중복'), throwsA(isA<ApiError>()));
    expect(auth.member!['nickname'], 'Vector');
    auth.dispose();
  });
}
