// ignore_for_file: implementation_imports, depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test_api/src/backend/declarer.dart';
import 'package:test_api/src/backend/test.dart';
import 'package:test_api/src/backend/suite.dart';
import 'package:test_api/src/backend/suite_platform.dart';
import 'package:test_api/src/backend/runtime.dart';
import 'package:vector_week01/workbook/app.dart';
import 'package:vector_week01/workbook/core.dart';

import '../test/workbook/fixtures.dart';
import '../test/workbook/core_test.dart' as cases;

final boundaryKey = GlobalKey();
final errors = <FlutterErrorDetails>[];
int currentWeek = 9;
Future<void> settle() async {
  await Future<void>.delayed(const Duration(milliseconds: 350));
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
  int week = 9,
  String route = '/my/favorites',
  DemoAuth? auth,
  DemoCatalog? catalog,
  DemoApi? api,
}) async {
  currentWeek = week;
  SharedPreferences.setMockInitialValues({
    'rememberedEmail': 'movie@example.com',
  });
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
              child: WorkbookApp(
                key: UniqueKey(),
                week: week,
                auth: auth ?? DemoAuth(),
                api: api ?? DemoApi(),
                catalog: catalog ?? DemoCatalog(),
                initialLocation: route,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await settle();
  for (final id in [1, 2, 3, 4]) {
    await precacheImage(
      AssetImage(sample(id).image),
      boundaryKey.currentContext!,
    );
  }
  await precacheImage(
    const AssetImage('assets/images/profile/profile_movielog.jpg'),
    boundaryKey.currentContext!,
  );
  await settle();
}

Future<void> tap(String label) async {
  final found = elements
      .where((e) => e.widget is Text && (e.widget as Text).data == label)
      .toList();
  if (found.isEmpty) throw StateError('Missing: $label');
  bool done = false;
  found.first.visitAncestorElements((e) {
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
  if (!done) throw StateError('No action: $label');
  await settle();
}

Future<void> input(String key, String value, {bool submit = false}) async {
  final field = elements
      .map((e) => e.widget)
      .whereType<TextField>()
      .firstWhere((w) => w.key == Key(key));
  field.controller!.text = value;
  field.onChanged?.call(value);
  if (submit) field.onSubmitted?.call(value);
  await settle();
}

Future<void> score(int value) async {
  elements
      .map((e) => e.widget)
      .whereType<IconButton>()
      .firstWhere((w) => w.tooltip == '$value점')
      .onPressed!();
  await settle();
}

Future<void> bottom() async {
  for (final e in elements.toList()) {
    if (e is StatefulElement && e.state is ScrollableState) {
      final s = e.state as ScrollableState;
      if (s.axisDirection == AxisDirection.down &&
          s.position.hasContentDimensions) {
        s.position.jumpTo(s.position.maxScrollExtent);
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
  final image =
      await (boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(
    '../../Week${currentWeek.toString().padLeft(2, '0')}_FE/screenshots/$name.png',
  );
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  image.dispose();
  stdout.writeln('CAPTURE week$currentWeek $name');
}

Future<void> verify() async {
  final declarer = Declarer();
  declarer.declare(cases.main);
  final suite = Suite(declarer.build(), SuitePlatform(Runtime.vm));
  final results = <Map<String, Object?>>[];
  for (final entry in suite.group.entries) {
    if (entry is! Test) continue;
    final live = entry.load(suite, groups: [suite.group]);
    await live.run();
    final passed = live.state.result.isPassing;
    results.add({'name': entry.name, 'passed': passed});
    stdout.writeln('${passed ? 'PASS' : 'FAIL'} ${entry.name}');
    for (final e in live.errors) {
      stderr.writeln(e);
    }
    await live.close();
  }
  final passed = results.every((r) => r['passed'] == true);
  for (final week in [8, 9]) {
    final file = File(
      '../../Week${week.toString().padLeft(2, '0')}_FE/verification.json',
    );
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'tests': results,
        'passed': passed,
        'renderer': 'Flutter headless / fixture API',
      }),
    );
  }
  if (!passed) throw StateError('Tests failed');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (e) {
    errors.add(e);
    FlutterError.presentError(e);
  };
  final font = File('/System/Library/Fonts/AppleSDGothicNeo.ttc');
  if (await font.exists()) {
    await (FontLoader('Manrope')..addFont(
          Future.value(ByteData.sublistView(await font.readAsBytes())),
        ))
        .load();
  }
  try {
    await verify();
    await mount(route: '/profile');
    await shot('01_profile_favorites_entry');
    await mount();
    await shot('02_favorites_list');
    await mount(api: DemoApi()..ids.clear());
    await shot('03_favorites_empty');
    await mount(api: DemoApi()..fail = true);
    await shot('04_favorites_error');
    await mount(catalog: DemoCatalog()..failed.add(2));
    await shot('05_favorites_partial_failure');
    await mount(route: '/movies');
    await shot('06_movies_page_1');
    await tap('더 보기');
    await bottom();
    await shot('07_movies_page_2');
    await mount(route: '/movies', catalog: DemoCatalog()..failNext = true);
    await tap('더 보기');
    await bottom();
    await shot('08_next_page_retry');
    final search = DemoCatalog();
    await mount(route: '/movies/search', catalog: search);
    await input('search', '별빛', submit: true);
    await shot('09_search_results');
    await input('search', '없는영화', submit: true);
    await shot('10_search_empty');
    search.failFirst = true;
    await input('search', '다시', submit: true);
    await shot('11_search_error');
    await mount(route: '/movies/3');
    await shot('12_movie_detail');
    await tap('평점 남기기');
    await score(4);
    await input('comment', '별빛과 음악이 오래 기억에 남아요.');
    await tap('즐겨찾기에도 추가');
    await shot('13_rating_favorite_dialog');
    await mount(
      route: '/movies/3',
      api: DemoApi()
        ..saveError = const ApiError('NETWORK', '네트워크 연결을 확인하고 다시 시도해주세요.'),
    );
    await tap('평점 남기기');
    await score(5);
    await input('comment', '저장 실패 후에도 유지되는 코멘트');
    await tap('확인');
    await shot('14_rating_retry_preserves_input');
    await mount(route: '/movies');
    await tap('무한 스크롤');
    await bottom();
    await shot('15_infinite_scroll');
    await mount();
    await tap(sample(1).title);
    await tap('즐겨찾기 해제');
    await back();
    await shot('16_favorites_after_removal');
    await mount(
      week: 8,
      route: '/login',
      auth: DemoAuth()..status = AuthStatus.loggedOut,
    );
    await shot('01_login_email_saved');
    await mount(week: 8, route: '/profile');
    await shot('02_profile_loaded');
    await mount(week: 8, route: '/profile', auth: DemoAuth()..mode = 'loading');
    await shot('03_profile_loading');
    await mount(week: 8, route: '/profile', auth: DemoAuth()..mode = 'error');
    await shot('04_profile_retry');
    await mount(week: 8, route: '/my/profile/edit');
    await shot('05_profile_edit');
    await input('nickname', 'Vector2');
    await back();
    await shot('06_discard_dialog');
    await mount(week: 8, route: '/my/ratings');
    await shot('07_my_ratings');
    await tap('수정');
    await shot('08_rating_edit');
    stdout.writeln(
      '22 core tests and 24 actual Flutter widget screenshots completed.',
    );
    exit(0);
  } catch (e, st) {
    stderr.writeln('$e\n$st');
    exit(1);
  }
}
