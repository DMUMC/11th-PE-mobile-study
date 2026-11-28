import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/data/models/tmdb_movie_page.dart';
import 'package:movielog/screens/movies_screen.dart';
import 'package:movielog/theme/app_theme.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/movie_list_view_model.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:provider/provider.dart';

import 'support/tmdb_fixture.dart';
import 'support/workbook_fixture.dart';
import 'support/week09_evidence.dart';

Map<String, Object?> favorite(int id, int movieId) => {
  'favoriteId': id,
  'movieId': movieId,
  'createdAt': '2026-09-06T12:14:03.000Z',
};

Finder key(String value) => find.byKey(Key(value));

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(prepareWeek09Evidence);
  test('다음 페이지 실패 뒤 같은 페이지를 재요청하고 이전 요청은 무시한다', () async {
    final vm = PagedMoviesViewModel();
    addTearDown(vm.dispose);
    final pages = <int>[];
    final latePage = Completer<TmdbMoviePageDto>();
    TmdbMoviePageDto make(int number, int id, {int total = 3}) =>
        TmdbMoviePageDto.fromJson(
          pageJson([movieJson(id)], page: number, totalPages: total),
        );

    await vm.loadFirst((page, _) async {
      pages.add(page);
      return switch (pages.length) {
        1 => make(page, 1),
        2 => throw StateError('일시 오류'),
        3 => make(page, 2),
        _ => latePage.future,
      };
    });
    expect(vm.movies.single.id, 1);
    await vm.loadNextPage();
    expect(vm.pageError, isNotNull);
    expect(vm.movies.single.id, 1);
    await vm.loadNextPage();
    expect(pages, [1, 2, 2]);
    expect(vm.movies.map((movie) => movie.id), [1, 2]);
    final old = vm.loadNextPage();
    await vm.loadFirst((page, _) async => make(page, 55, total: 1));
    latePage.complete(make(3, 999));
    await old;
    expect(pages, [1, 2, 2, 3]);
    expect(vm.movies.single.id, 55);
    expect(vm.isLoadingMore, isFalse);
    expect(vm.hasMore, isFalse);
  });

  test('장르 변경에서 이전 페이지 응답이 도착해도 새 장르 목록이 유지된다', () async {
    final latePage = Completer<ResponseBody>();
    final started = Completer<void>();
    final f = fixture(
      adapter: FixtureAdapter(
        respond: (options) async {
          if (options.path == '/genre/movie/list') {
            return FixtureAdapter.json({
              'genres': [
                {'id': 28, 'name': '액션'},
                {'id': 878, 'name': 'SF'},
              ],
            });
          }
          final page = options.queryParameters['page'] as int;
          if (options.queryParameters['with_genres'] == '878') {
            return FixtureAdapter.json(pageJson([movieJson(878)]));
          }
          if (page == 2) {
            started.complete();
            return latePage.future;
          }
          return FixtureAdapter.json(pageJson([movieJson(28)], totalPages: 2));
        },
      ),
    );
    final vm = MovieListViewModel(
      f.service,
      preferenceStore: MemoryGenreStore(),
    );
    addTearDown(vm.dispose);
    await vm.loadInitial();
    final old = vm.loadNextPage();
    await started.future;
    await vm.selectGenres([878]);
    latePage.complete(
      FixtureAdapter.json(pageJson([movieJson(999)], page: 2, totalPages: 2)),
    );
    await old;
    expect(vm.selectedGenreIds, [878]);
    expect(vm.movies.single.id, 878);
  });

  testWidgets('검색은 500ms 뒤 최신 검색어만 요청하고 제출·빈 결과·오류를 처리한다', (tester) async {
    final delayedSearch = Completer<ResponseBody>();
    final queries = <String>[];
    final f = fixture(
      adapter: FixtureAdapter(
        respond: (options) async {
          final query = options.queryParameters['query'] as String;
          expect(options.path, '/search/movie');
          queries.add(query);
          if (query == '이전') return delayedSearch.future;
          if (query == '실패') return FixtureAdapter.json({}, 503);
          if (query == '없음') return FixtureAdapter.json(pageJson([]));
          return FixtureAdapter.json(pageJson([movieJson(345)]));
        },
      ),
    );
    await pumpApp(tester, '/movies/search', signedIn: true, tmdb: f.service);
    final field = key('movieSearchField');
    await tester.enterText(field, '이');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(field, '이전');
    await tester.pump(const Duration(milliseconds: 499));
    expect(queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(queries, ['이전']);
    await tester.enterText(field, '  현재  ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    delayedSearch.complete(FixtureAdapter.json(pageJson([movieJson(999)])));
    await tester.pump();
    expect(queries, ['이전', '현재']);
    expect(key('movie-card-345'), findsOneWidget);
    expect(key('movie-card-999'), findsNothing);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await captureWeek09Frame(tester, 'search-results');
    await tester.enterText(field, '없음');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없습니다.'), findsOneWidget);
    await captureWeek09Frame(tester, 'search-empty');
    await tester.enterText(field, '실패');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('영화를 불러오지 못했어요. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
    await captureWeek09Frame(tester, 'search-error');
    await tester.enterText(field, '   ');
    await tester.pump(const Duration(milliseconds: 600));
    expect(queries, ['이전', '현재', '없음', '실패']);
  });

  testWidgets('수동 더 보기 실패·재시도에서 기존 목록을 유지하고 마지막 페이지에서 숨긴다', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var attempts = 0;
    final requests = <int>[];
    final f = fixture(
      adapter: FixtureAdapter(
        respond: (options) async {
          if (options.path == '/genre/movie/list') {
            return FixtureAdapter.json({'genres': []});
          }
          final page = options.queryParameters['page'] as int;
          requests.add(page);
          if (page == 2 && attempts++ == 0) return FixtureAdapter.json({}, 503);
          return FixtureAdapter.json(
            pageJson([movieJson(page)], page: page, totalPages: 2),
          );
        },
      ),
    );
    final vm = MovieListViewModel(
      f.service,
      preferenceStore: MemoryGenreStore(),
    );
    addTearDown(vm.dispose);
    await tester.runAsync(vm.loadInitial);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: vm,
          child: const MoviesScreen(autoPaging: false),
        ),
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, [1]);
    await tester.scrollUntilVisible(
      key('loadMoreMovies'),
      350,
      scrollable: find.byType(Scrollable).last,
    );
    await captureWeek09Frame(tester, 'paging-more');
    await tap(tester, key('loadMoreMovies'));
    expect(find.widgetWithText(OutlinedButton, '다시 시도'), findsOneWidget);
    expect(vm.movies.single.id, 1);
    await captureWeek09Frame(tester, 'paging-retry');
    await tap(tester, key('loadMoreMovies'));
    expect(requests, [1, 2, 2]);
    expect(vm.movies.map((movie) => movie.id), [1, 2]);
    await captureWeek09Frame(tester, 'paging-appended');
    expect(key('loadMoreMovies'), findsNothing);
  });

  testWidgets('즐겨찾기 목록의 부분 실패와 상세에서 해제한 뒤 복귀 갱신을 확인한다', (tester) async {
    var selected = true;
    var secondMovieFetches = 0;
    final backend = FixtureAdapter(
      respond: (options) async {
        expect(options.headers['Authorization'], 'Bearer test-token');
        if (options.path.endsWith('/me')) {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        if (options.path == '/v8/favorites') {
          return FixtureAdapter.json(
            envelope(
              200,
              result: [if (selected) favorite(1, 550), favorite(2, 998)],
            ),
          );
        }
        expect(options.path, '/v8/favorites/550');
        if (options.method == 'DELETE') {
          selected = false;
          return FixtureAdapter.json(envelope(200));
        }
        return FixtureAdapter.json(
          envelope(200, result: {'isFavorite': selected}),
        );
      },
    );
    final f = fixture(
      adapter: FixtureAdapter(
        respond: (options) async {
          if (options.path == '/genre/movie/list') {
            return FixtureAdapter.json({'genres': []});
          }
          if (options.path == '/movie/998') {
            return ++secondMovieFetches == 1
                ? FixtureAdapter.json({}, 404)
                : FixtureAdapter.json(movieJson(998));
          }
          return FixtureAdapter.json(movieJson(550));
        },
      ),
    );
    final router = await pumpApp(
      tester,
      '/my',
      signedIn: true,
      backend: backend,
      tmdb: f.service,
    );
    await tap(tester, find.text('내 즐겨찾기'));
    expect(router.state.uri.path, '/my/favorites');
    expect(find.textContaining('영화 ID 998'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorites-partial');
    await tap(tester, find.text('정보 재조회'));
    expect(key('movie-card-998'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorites-restored-item');
    await tap(tester, key('movie-card-550'));
    expect(router.state.uri.path, '/movies/550');
    await tester.scrollUntilVisible(
      key('favoriteButton'),
      450,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(tester, key('favoriteButton'));
    expect(find.text('즐겨찾기에서 삭제했습니다.'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorite-removed-from-list');
    await tap(tester, key('detailBackButton'));
    expect(router.state.uri.path, '/my/favorites');
    expect(key('movie-card-550'), findsNothing);
    expect(key('movie-card-998'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorites-after-back');
  });

  testWidgets('평점 다이얼로그의 네트워크 오류는 입력을 유지하고 통합 저장 뒤 북마크를 갱신한다', (tester) async {
    var selected = false;
    var attempts = 0;
    final api = FixtureAdapter(
      respond: (options) async {
        if (options.path.endsWith('/me')) {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        if (options.path == '/v8/favorites/550') {
          return FixtureAdapter.json(
            envelope(200, result: {'isFavorite': selected}),
          );
        }
        expect(options.path, '/v8/movie-records');
        expect(options.data, {
          'movieId': 550,
          'score': 4,
          'comment': '다시 볼 영화',
          'addToFavorites': true,
        });
        if (++attempts == 1) {
          throw DioException.connectionError(
            requestOptions: options,
            reason: 'offline',
          );
        }
        selected = true;
        return FixtureAdapter.json(
          envelope(
            201,
            result: {
              'rating': ratingJson(71, 550, '다시 볼 영화', score: 4),
              'favorite': favorite(1, 550),
            },
          ),
          201,
        );
      },
    );
    await pumpApp(tester, '/movies/550', signedIn: true, backend: api);
    await tap(tester, key('openRatingDialog'));
    final stars = key('ratingInput');
    await tester.tapAt(
      tester.getTopLeft(stars) + Offset(tester.getSize(stars).width * .7, 20),
    );
    await tester.enterText(key('ratingCommentField'), '다시 볼 영화');
    await tap(tester, key('addToFavoritesCheckbox'));
    final confirm = find.descendant(
      of: key('submitRatingButton'),
      matching: find.byType(ElevatedButton),
    );
    await tap(tester, confirm);
    expect(find.text('평점 요청에 실패했습니다. 잠시 후 다시 시도해 주세요.'), findsOneWidget);
    expect(
      tester.widget<TextField>(key('ratingCommentField')).controller!.text,
      '다시 볼 영화',
    );
    expect(
      tester.widget<CheckboxListTile>(key('addToFavoritesCheckbox')).value,
      isTrue,
    );
    await captureWeek09Frame(tester, 'record-retry');
    await tap(tester, confirm);
    expect(find.text('평점을 저장했습니다.'), findsOneWidget);
    await captureWeek09Frame(tester, 'record-saved');
    await tester.scrollUntilVisible(
      key('favoriteButton'),
      450,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.descendant(
        of: key('favoriteButton'),
        matching: find.byIcon(Icons.bookmark),
      ),
      findsOneWidget,
    );
  });

  testWidgets('현재 토큰 401에서 이전 목록을 버리고 한 번만 세션을 지운다', (tester) async {
    final storage = MemoryTokenStorage('test-token');
    final api = FixtureAdapter(
      respond: (options) async {
        if (options.path.endsWith('/me')) {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        return FixtureAdapter.json(envelope(401, code: 'AUTH401_4'), 401);
      },
    );
    final router = await pumpApp(
      tester,
      '/my/favorites',
      storage: storage,
      backend: api,
    );
    expect(router.state.uri.path, '/login');
    expect(storage.token, isNull);
    expect(storage.deletes, 1);
  });

  testWidgets('즐겨찾기 403은 오류와 재시도를 표시하고 세션을 지우지 않는다', (tester) async {
    final storage = MemoryTokenStorage('test-token');
    final api = FixtureAdapter(
      respond: (options) async {
        if (options.path.endsWith('/me')) {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        return FixtureAdapter.json(
          envelope(403, code: 'FORBIDDEN', message: '조회할 권한이 없습니다.'),
          403,
        );
      },
    );
    final router = await pumpApp(
      tester,
      '/my/favorites',
      storage: storage,
      backend: api,
    );
    expect(router.state.uri.path, '/my/favorites');
    expect(find.text('조회할 권한이 없습니다.'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorites-error');
    expect(
      tester.element(find.byType(Scaffold).last).read<AuthViewModel>().status,
      AuthStatus.signedIn,
    );
    expect(storage.deletes, 0);
  });

  testWidgets('북마크 등록・해제 충돌과 타임아웃은 GET으로 확인하고 추가 POST를 반복하지 않는다', (
    tester,
  ) async {
    var selected = false;
    var posts = 0;
    var deletes = 0;
    var reads = 0;
    final api = FixtureAdapter(
      respond: (options) async {
        if (options.path.endsWith('/me')) {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        if (options.method == 'POST') {
          expect(options.path, '/v8/favorites');
          expect(options.data, {'movieId': 550});
          selected = true;
          posts++;
          if (posts == 1) {
            return FixtureAdapter.json(
              envelope(201, result: favorite(1, 550)),
              201,
            );
          }
          if (posts == 2) {
            return FixtureAdapter.json(
              envelope(409, code: 'FAVORITE409_1'),
              409,
            );
          }
          throw DioException.receiveTimeout(
            timeout: const Duration(seconds: 10),
            requestOptions: options,
          );
        }
        expect(options.path, '/v8/favorites/550');
        if (options.method == 'DELETE') {
          selected = false;
          deletes++;
          return deletes == 1
              ? FixtureAdapter.json(envelope(200))
              : FixtureAdapter.json(envelope(404, code: 'FAVORITE404_1'), 404);
        }
        reads++;
        return FixtureAdapter.json(
          envelope(200, result: {'isFavorite': selected}),
        );
      },
    );
    await pumpApp(tester, '/movies/550', signedIn: true, backend: api);
    final button = key('favoriteButton');
    await tester.scrollUntilVisible(
      button,
      450,
      scrollable: find.byType(Scrollable).last,
    );
    await captureWeek09Frame(tester, 'favorite-before');
    await tap(tester, button);
    expect(find.text('즐겨찾기에 추가했습니다.'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorite-added');
    await tap(tester, button);
    expect(find.text('즐겨찾기에서 삭제했습니다.'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorite-removed');
    await tap(tester, button);
    expect(reads, 2);
    await tap(tester, button);
    expect(reads, 3);
    await tap(tester, button);
    expect(posts, 3);
    expect(deletes, 2);
    expect(reads, 4);
    expect(
      find.descendant(of: button, matching: find.byIcon(Icons.bookmark)),
      findsOneWidget,
    );
  });

  testWidgets('로그아웃 후 다른 계정의 즐겨찾기에 이전 데이터가 표시되지 않는다', (tester) async {
    final api = FixtureAdapter(
      respond: (options) async {
        if (options.path == '/v8/auth/login') {
          expect(options.headers.containsKey('Authorization'), isFalse);
          return FixtureAdapter.json(
            envelope(
              200,
              result: {'nickname': '새 영화팬', 'accessToken': 'second-fixture'},
            ),
          );
        }
        if (options.path.endsWith('/me')) {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        expect(options.path, '/v8/favorites');
        return FixtureAdapter.json(
          envelope(
            200,
            result: options.headers['Authorization'] == 'Bearer test-token'
                ? [favorite(1, 550)]
                : [],
          ),
        );
      },
    );
    final router = await pumpApp(tester, '/my', signedIn: true, backend: api);
    await tap(tester, find.text('내 즐겨찾기'));
    expect(key('movie-card-550'), findsOneWidget);
    await captureWeek09Frame(tester, 'favorites-account-a');
    await tap(tester, find.byType(BackButton));
    await tap(tester, key('logoutButton'));
    expect(router.state.uri.path, '/login');
    await tester.enterText(key('loginEmail'), 'second@example.com');
    await tester.enterText(key('loginPassword'), 'Fixture1!');
    await tap(
      tester,
      find.descendant(
        of: key('loginSubmit'),
        matching: find.byType(ElevatedButton),
      ),
    );
    await tap(tester, find.text('마이'));
    await tap(tester, find.text('내 즐겨찾기'));
    expect(find.text('등록한 즐겨찾기가 없습니다.'), findsOneWidget);
    expect(key('movie-card-550'), findsNothing);
    expect(
      api.requests
          .where((request) => request.path == '/v8/favorites')
          .map((request) => request.headers['Authorization']),
      ['Bearer test-token', 'Bearer second-fixture'],
    );
    await captureWeek09Frame(tester, 'favorites-account-b');
  });

  testWidgets('영화 목록 검색 버튼과 검색 결과 카드로 상세에 이동한다', (tester) async {
    final router = await pumpApp(tester, '/movies', signedIn: true);
    await captureWeek09Frame(tester, 'search-entry');
    await tap(tester, key('openMovieSearch'));
    expect(router.state.uri.path, '/movies/search');
    await tester.enterText(key('movieSearchField'), '영화');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await captureWeek09Frame(tester, 'search-submit-results');
    await tap(tester, key('movie-card-1'));
    expect(router.state.uri.path, '/movies/1');
    await captureWeek09Frame(tester, 'search-to-detail');
  });

  testWidgets('무한 스크롤 모드에서 영화 목록의 끝 근처에 도달하면 다음 페이지를 자동 요청한다', (tester) async {
    final f = fixture();
    final vm = MovieListViewModel(
      f.service,
      preferenceStore: MemoryGenreStore(),
    );
    addTearDown(vm.dispose);
    await tester.runAsync(vm.loadInitial);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider.value(
          value: vm,
          child: const MoviesScreen(autoPaging: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      key('movie-card-20'),
      360,
      scrollable: scroll,
    );
    await tester.pumpAndSettle();
    final pages = f.adapter.requests
        .where((request) => request.path == '/discover/movie')
        .map((request) => request.queryParameters['page']);
    expect(pages, [1, 2]);
    expect(vm.movies.length, 40);
    expect(key('loadMoreMovies'), findsNothing);
  });
}
