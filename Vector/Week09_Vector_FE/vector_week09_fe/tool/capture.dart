// Actual Flutter widget rendering with deterministic API fixtures. No live-server claim.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:vector_week01/week09/app.dart';
import 'package:vector_week01/week09/session.dart';

import '../test/week09/fixtures.dart';

final boundaryKey = GlobalKey();
final errors = <FlutterErrorDetails>[];
Future<void> settle() async {
  await Future<void>.delayed(const Duration(milliseconds: 400));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Iterable<Element> walk(Element root) sync* {
  yield root;
  final children = <Element>[];
  root.visitChildElements(children.add);
  for (final child in children) {
    yield* walk(child);
  }
}

Iterable<Element> get elements => walk(boundaryKey.currentContext! as Element);
Future<void> mount({
  String route = '/my/favorites',
  DemoMovies? movies,
  DemoFavorites? favorites,
  DemoRecords? records,
}) async {
  final api = favorites ?? DemoFavorites();
  final app = Week09App(
    key: UniqueKey(),
    auth: signedIn(),
    movies: movies ?? DemoMovies(),
    favorites: api,
    records: records ?? DemoRecords(api),
    initialLocation: route,
  );
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: 430,
          maxWidth: 430,
          minHeight: 932,
          maxHeight: 932,
          child: RepaintBoundary(
            key: boundaryKey,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(430, 932)),
              child: app,
            ),
          ),
        ),
      ),
    ),
  );
  await settle();
  for (final id in [1, 2, 3, 4]) {
    await precacheImage(
      AssetImage(demoMovie(id).image),
      boundaryKey.currentContext!,
    );
  }
  await settle();
}

Future<void> tap(String label) async {
  final matches = elements
      .where((e) => e.widget is Text && (e.widget as Text).data == label)
      .toList();
  if (matches.isEmpty) throw StateError('Missing text: $label');
  bool done = false;
  matches.first.visitAncestorElements((e) {
    final w = e.widget;
    if (w is ButtonStyleButton && w.onPressed != null) {
      w.onPressed!();
      done = true;
      return false;
    }
    if (w is ListTile && w.onTap != null) {
      w.onTap!();
      done = true;
      return false;
    }
    if (w is InkWell && w.onTap != null) {
      w.onTap!();
      done = true;
      return false;
    }
    if (w is CheckboxListTile && w.onChanged != null) {
      w.onChanged!(!(w.value ?? false));
      done = true;
      return false;
    }
    if (w is SwitchListTile && w.onChanged != null) {
      w.onChanged!(!w.value);
      done = true;
      return false;
    }
    return true;
  });
  if (!done) throw StateError('No enabled action for $label');
  await settle();
}

Future<void> score(int score) async {
  final button = elements
      .map((e) => e.widget)
      .whereType<IconButton>()
      .firstWhere((w) => w.tooltip == '$score점');
  button.onPressed!();
  await settle();
}

Future<void> text(String key, String value, {bool submit = false}) async {
  final input = elements
      .map((e) => e.widget)
      .whereType<TextField>()
      .firstWhere((w) => w.key == Key(key));
  input.controller!.text = value;
  input.onChanged?.call(value);
  if (submit) input.onSubmitted?.call(value);
  await settle();
}

Future<void> bottom() async {
  for (final e in elements.toList()) {
    if (e is StatefulElement && e.state is ScrollableState) {
      final state = e.state as ScrollableState;
      if (state.axisDirection == AxisDirection.down &&
          state.position.hasContentDimensions) {
        state.position.jumpTo(state.position.maxScrollExtent);
      }
    }
  }
  await settle();
}

Future<void> back() async {
  final e = elements.firstWhere((e) => e.widget is BackButton);
  final w = e.widget as BackButton;
  if (w.onPressed != null) {
    w.onPressed!();
  } else {
    await Navigator.of(e).maybePop();
  }
  await settle();
}

Future<void> shot(String name) async {
  if (errors.isNotEmpty) {
    throw StateError(errors.map((e) => e.exceptionAsString()).join('\n'));
  }
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('../Week09_Screenshots/$name.png');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  image.dispose();
  stdout.writeln('CAPTURE $name');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    errors.add(details);
    FlutterError.presentError(details);
  };
  final font = File('/System/Library/Fonts/AppleSDGothicNeo.ttc');
  if (await font.exists()) {
    await (FontLoader('Manrope')..addFont(
          Future.value(ByteData.sublistView(await font.readAsBytes())),
        ))
        .load();
  }
  try {
    await mount(route: '/profile');
    await shot('01_profile_favorites_entry');
    await mount();
    await shot('02_favorites_list');
    await mount(favorites: DemoFavorites()..ids.clear());
    await shot('03_favorites_empty');
    await mount(favorites: DemoFavorites()..fail = true);
    await shot('04_favorites_error');
    await mount(movies: DemoMovies()..failedIds.add(2));
    await shot('05_favorites_partial_failure');
    await mount(route: '/movies');
    await shot('06_movies_page_1');
    await tap('더 보기');
    await bottom();
    await shot('07_movies_page_2');
    await mount(route: '/movies', movies: DemoMovies()..failNext = true);
    await tap('더 보기');
    await bottom();
    await shot('08_next_page_retry');
    final search = DemoMovies();
    await mount(route: '/movies/search', movies: search);
    await text('movie-search-input', '별빛', submit: true);
    await shot('09_search_results');
    await text('movie-search-input', '없는영화', submit: true);
    await shot('10_search_empty');
    search.failFirst = true;
    await text('movie-search-input', '다시', submit: true);
    await shot('11_search_error');
    await mount(route: '/movies/3');
    await shot('12_movie_detail');
    await tap('평점 남기기');
    await score(4);
    await text('rating-comment', '별빛과 음악이 오래 기억에 남아요.');
    await tap('즐겨찾기에도 추가');
    await shot('13_rating_favorite_dialog');
    final favorites = DemoFavorites();
    final records = DemoRecords(favorites)
      ..failure = const ApiFailure('NETWORK', '네트워크 연결을 확인하고 다시 시도해주세요.');
    await mount(route: '/movies/3', favorites: favorites, records: records);
    await tap('평점 남기기');
    await score(5);
    await text('rating-comment', '저장 실패 후에도 유지되는 코멘트');
    await tap('확인');
    await shot('14_rating_retry_preserves_input');
    await mount(route: '/movies');
    await tap('무한 스크롤');
    await bottom();
    await shot('15_infinite_scroll');
    await mount();
    await tap(demoMovie(1).title);
    await tap('즐겨찾기 해제');
    await back();
    await shot('16_favorites_after_removal');
    stdout.writeln(
      'All 16 Flutter widget captures saved. API fixtures were used.',
    );
    exit(0);
  } catch (e, st) {
    stderr.writeln('$e\n$st');
    exit(1);
  }
}
