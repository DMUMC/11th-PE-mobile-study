import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_week01/week09/paged_movies_view_model.dart';
import 'package:vector_week01/week09/movie_page.dart';
import 'package:vector_week01/week09/favorite_api_service.dart';
import 'package:vector_week01/week09/favorites_view_model.dart';
import 'package:vector_week01/week09/movie_detail_view_model.dart';
import 'package:vector_week01/week09/session.dart';

import 'fixtures.dart';

void main() {
  test(
    'initial load fetches only page 1; next appends and stops at last page',
    () async {
      final api = DemoMovies();
      final model = PagedMoviesViewModel(api);
      await model.reset();
      expect(api.calls.map((e) => e.page), [1]);
      expect(model.items.length, 2);
      await model.loadNextPage();
      expect(model.items.length, 4);
      expect(model.hasMore, false);
      await model.loadNextPage();
      expect(api.calls.length, 2);
      model.dispose();
    },
  );
  test('page failure preserves cards; retry requests same page', () async {
    final api = DemoMovies()..failNext = true;
    final model = PagedMoviesViewModel(api);
    await model.reset();
    await model.loadNextPage();
    expect(model.items.length, 2);
    expect(model.page, 1);
    expect(model.nextError, isNotNull);
    api.failNext = false;
    await model.loadNextPage();
    expect(api.calls.map((e) => e.page), [1, 2, 2]);
    expect(model.items.length, 4);
    model.dispose();
  });
  test('duplicate next requests are ignored', () async {
    final api = DemoMovies();
    final model = PagedMoviesViewModel(api);
    await model.reset();
    final pending = Completer<MoviePage>();
    api.respond = (page, genre, query) => pending.future;
    final first = model.loadNextPage();
    final second = model.loadNextPage();
    expect(api.calls.length, 2);
    pending.complete(MoviePage(movies: [demoMovie(3)], page: 2, totalPages: 2));
    await Future.wait([first, second]);
    expect(model.items.length, 3);
    model.dispose();
  });
  test('slow previous genre cannot overwrite new genre', () async {
    final old = Completer<MoviePage>();
    final api = DemoMovies()
      ..respond = (page, genre, query) => genre == 18
          ? old.future
          : Future.value(
              MoviePage(movies: [demoMovie(9)], page: 1, totalPages: 1),
            );
    final model = PagedMoviesViewModel(api);
    final pending = model.reset(genreId: 18);
    await model.reset(genreId: 28);
    old.complete(MoviePage(movies: [demoMovie(1)], page: 1, totalPages: 2));
    await pending;
    expect(model.items.single.id, '9');
    expect(model.genreId, 28);
    model.dispose();
  });
  test('slow old search ignored; blank query makes no request', () async {
    final old = Completer<MoviePage>();
    final api = DemoMovies()
      ..respond = (page, genre, query) => query == 'old'
          ? old.future
          : Future.value(
              MoviePage(movies: [demoMovie(8)], page: 1, totalPages: 1),
            );
    final model = PagedMoviesViewModel(api);
    final pending = model.reset(query: 'old');
    await model.reset(query: 'new');
    old.complete(MoviePage(movies: [demoMovie(1)], page: 1, totalPages: 1));
    await pending;
    expect(model.items.single.id, '8');
    final count = api.calls.length;
    await model.reset(query: '   ', fetch: false);
    expect(api.calls.length, count);
    expect(model.items, isEmpty);
    model.dispose();
  });
  test('duplicate movie IDs are deduplicated', () async {
    final api = DemoMovies()
      ..respond = (page, g, q) async => MoviePage(
        movies: [demoMovie(1), demoMovie(1)],
        page: page,
        totalPages: 2,
      );
    final vm = PagedMoviesViewModel(api);
    await vm.reset();
    await vm.loadNextPage();
    expect(vm.items.length, 1);
    vm.dispose();
  });
  test('dispose invalidates pending response', () async {
    final pending = Completer<MoviePage>();
    final api = DemoMovies()..respond = (p, g, q) => pending.future;
    final vm = PagedMoviesViewModel(api);
    final load = vm.reset();
    vm.dispose();
    pending.complete(const MoviePage(movies: [], page: 1, totalPages: 1));
    await load;
  });
  test(
    'favorite item failure does not hide other movies; item retry works',
    () async {
      final auth = signedIn(),
          api = DemoFavorites(),
          movies = DemoMovies()..failedIds.add(2);
      final vm = FavoritesViewModel(api, movies, auth);
      await vm.load();
      expect(vm.items.length, 2);
      expect(vm.items.last.movie, isNull);
      movies.failedIds.clear();
      await vm.retryMovie(2);
      expect(vm.items.last.movie, isNotNull);
      vm.dispose();
      auth.dispose();
    },
  );
  test(
    'logout clears favorites immediately and ignores late list response',
    () async {
      final auth = signedIn(), api = DemoFavorites(), movies = DemoMovies();
      final vm = FavoritesViewModel(api, movies, auth);
      await vm.load();
      api.pending = Completer<List<FavoriteResponseDto>>();
      final pending = vm.load();
      await auth.logout();
      expect(vm.items, isEmpty);
      api.pending!.complete([const FavoriteResponseDto(3)]);
      await pending;
      expect(vm.items, isEmpty);
      vm.dispose();
      auth.dispose();
    },
  );
  test('account switch invalidates old favorite cards', () async {
    final auth = signedIn(), api = DemoFavorites();
    final vm = FavoritesViewModel(api, DemoMovies(), auth);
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
  test('remove in detail then reload favorites removes card', () async {
    final auth = signedIn(), api = DemoFavorites(), movies = DemoMovies();
    final favorites = FavoritesViewModel(api, movies, auth);
    await favorites.load();
    final detail = MovieDetailViewModel(1, movies, api, DemoRecords(api), auth);
    await detail.load();
    expect(detail.favorite, true);
    await detail.toggleFavorite();
    await favorites.load();
    expect(detail.favorite, false);
    expect(favorites.items.any((e) => e.movieId == 1), false);
    detail.dispose();
    favorites.dispose();
    auth.dispose();
  });
}
