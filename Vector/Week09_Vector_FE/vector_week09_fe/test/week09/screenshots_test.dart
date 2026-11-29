import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vector_week01/week09/app.dart';
import 'package:vector_week01/week09/movie_page.dart';
import 'package:vector_week01/week09/session.dart';

import 'fixtures.dart';

// Actual Flutter widget renders with deterministic API doubles, not live-server captures.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final korean = File('/System/Library/Fonts/AppleSDGothicNeo.ttc');
    if (await korean.exists()) {
      await (FontLoader('Manrope')..addFont(
            Future.value(ByteData.sublistView(await korean.readAsBytes())),
          ))
          .load();
    }
    final root =
        Platform.environment['FLUTTER_ROOT'] ??
        '/Users/inseong/development/flutter';
    final icons = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await icons.exists()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(await icons.readAsBytes())),
          ))
          .load();
    }
  });
  Future<void> mount(
    WidgetTester t, {
    String route = '/my/favorites',
    DemoMovies? movies,
    DemoFavorites? favorites,
    DemoRecords? records,
  }) async {
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final api = favorites ?? DemoFavorites();
    await t.pumpWidget(
      Week09App(
        auth: signedIn(),
        movies: movies ?? DemoMovies(),
        favorites: api,
        records: records ?? DemoRecords(api),
        initialLocation: route,
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // Decode local posters before capturing; avoid empty circles/placeholder-only screenshots.
    await t.runAsync(() async {
      final context = t.element(find.byType(MaterialApp));
      for (final id in [1, 2, 3, 4]) {
        await precacheImage(AssetImage(demoMovie(id).image), context);
      }
    });
    await t.pump(const Duration(milliseconds: 200));
  }

  Future<void> shot(WidgetTester t, String name) async {
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../Week09_Screenshots/$name.png'),
    );
  }

  testWidgets('profile favorites entry', (t) async {
    await mount(t, route: '/profile');
    await shot(t, '01_profile_favorites_entry');
  });
  testWidgets('favorite list', (t) async {
    await mount(t);
    await shot(t, '02_favorites_list');
  });
  testWidgets('favorite empty', (t) async {
    await mount(t, favorites: DemoFavorites()..ids.clear());
    await shot(t, '03_favorites_empty');
  });
  testWidgets('favorite list error', (t) async {
    await mount(t, favorites: DemoFavorites()..fail = true);
    await shot(t, '04_favorites_error');
  });
  testWidgets('one movie metadata failure', (t) async {
    await mount(t, movies: DemoMovies()..failedIds.add(2));
    await shot(t, '05_favorites_partial_failure');
  });
  testWidgets('first page and append second page', (t) async {
    await mount(t, route: '/movies');
    await shot(t, '06_movies_page_1');
    await t.ensureVisible(find.text('더 보기'));
    await t.tap(find.text('더 보기'));
    await t.pumpAndSettle();
    await t.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await t.pumpAndSettle();
    await shot(t, '07_movies_page_2');
  });
  testWidgets('next page failure retains existing cards', (t) async {
    await mount(t, route: '/movies', movies: DemoMovies()..failNext = true);
    await t.ensureVisible(find.text('더 보기'));
    await t.tap(find.text('더 보기'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('다음 페이지 다시 시도'));
    await shot(t, '08_next_page_retry');
  });
  testWidgets('search results empty and error', (t) async {
    final movies = DemoMovies();
    await mount(t, route: '/movies/search', movies: movies);
    await t.enterText(find.byKey(const Key('movie-search-input')), '별빛');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    await shot(t, '09_search_results');
    await t.enterText(find.byKey(const Key('movie-search-input')), '없는영화');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    await shot(t, '10_search_empty');
    movies.failFirst = true;
    await t.enterText(find.byKey(const Key('movie-search-input')), '다시');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    await shot(t, '11_search_error');
  });
  testWidgets('detail and rating with favorite checkbox', (t) async {
    await mount(t, route: '/movies/3');
    await shot(t, '12_movie_detail');
    await t.ensureVisible(find.text('평점 남기기'));
    await t.tap(find.text('평점 남기기'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('4점'));
    await t.enterText(
      find.byKey(const Key('rating-comment')),
      '별빛과 음악이 오래 기억에 남아요.',
    );
    await t.tap(find.text('즐겨찾기에도 추가'));
    await t.pumpAndSettle();
    await shot(t, '13_rating_favorite_dialog');
  });
  testWidgets('rating network failure keeps input', (t) async {
    final favorites = DemoFavorites();
    final records = DemoRecords(favorites)
      ..failure = const ApiFailure('NETWORK', '네트워크 연결을 확인하고 다시 시도해주세요.');
    await mount(t, route: '/movies/3', favorites: favorites, records: records);
    await t.ensureVisible(find.text('평점 남기기'));
    await t.tap(find.text('평점 남기기'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('5점'));
    await t.enterText(
      find.byKey(const Key('rating-comment')),
      '저장 실패 후에도 유지되는 코멘트',
    );
    await t.tap(find.text('확인'));
    await t.pumpAndSettle();
    await shot(t, '14_rating_retry_preserves_input');
  });
  testWidgets('infinite scroll mode', (t) async {
    await mount(t, route: '/movies');
    await t.tap(find.byType(SwitchListTile));
    await t.pumpAndSettle();
    await shot(t, '15_infinite_scroll');
  });
  testWidgets('favorite removed in detail disappears on return', (t) async {
    await mount(t);
    await t.tap(find.text(demoMovie(1).title));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('즐겨찾기 해제'));
    await t.tap(find.text('즐겨찾기 해제'));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text(demoMovie(1).title), findsNothing);
    await shot(t, '16_favorites_after_removal');
  });
  testWidgets('search submit only, debounce and empty request guard', (
    t,
  ) async {
    final movies = DemoMovies();
    await mount(t, route: '/movies/search', movies: movies);
    await t.enterText(find.byKey(const Key('movie-search-input')), '별빛');
    await t.pump(const Duration(milliseconds: 600));
    expect(movies.calls, isEmpty);
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(movies.calls.length, 1);
    await t.tap(find.byType(SwitchListTile));
    await t.pump(const Duration(milliseconds: 200));
    await t.enterText(find.byKey(const Key('movie-search-input')), '별빛2');
    await t.pump(const Duration(milliseconds: 300));
    expect(movies.calls.length, 1);
    await t.pump(const Duration(milliseconds: 201));
    await t.pumpAndSettle();
    expect(movies.calls.length, 2);
    await t.enterText(find.byKey(const Key('movie-search-input')), '   ');
    await t.pump(const Duration(milliseconds: 600));
    expect(movies.calls.length, 2);
  });
  testWidgets('disposing search cancels debounce timer', (t) async {
    final movies = DemoMovies();
    await mount(t, route: '/movies/search', movies: movies);
    await t.tap(find.byType(SwitchListTile));
    await t.enterText(find.byKey(const Key('movie-search-input')), '별빛');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 600));
    expect(movies.calls, isEmpty);
  });
  testWidgets('old auto-search response ignored during debounce gap', (
    t,
  ) async {
    final pending = Completer<MoviePage>();
    final movies = DemoMovies()..respond = (p, g, q) => pending.future;
    await mount(t, route: '/movies/search', movies: movies);
    await t.tap(find.byType(SwitchListTile));
    await t.enterText(find.byKey(const Key('movie-search-input')), 'old');
    await t.pump(const Duration(milliseconds: 501));
    await t.enterText(find.byKey(const Key('movie-search-input')), 'new');
    pending.complete(MoviePage(movies: [demoMovie(1)], page: 1, totalPages: 1));
    await t.pump();
    expect(find.text(demoMovie(1).title), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
