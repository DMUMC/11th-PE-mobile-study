import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/data/models/rating_dto.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/widgets/movie_rating_input.dart';
import 'package:provider/provider.dart';

import 'support/tmdb_fixture.dart';
import 'support/workbook_fixture.dart';

Finder _key(String value) => find.byKey(ValueKey(value));
Finder _button(String key) =>
    find.descendant(of: _key(key), matching: find.byType(ElevatedButton));

Future<void> _tap(
  WidgetTester tester,
  Finder finder, {
  bool wait = true,
}) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  if (wait) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('가입 제출의 비밀번호 400, 기타 400, 최종 409를 구분하고 성공 후 로그인으로 이동한다', (
    tester,
  ) async {
    final pending = Completer<ResponseBody>();
    var submits = 0;
    final storage = MemoryTokenStorage();
    final backend = FixtureAdapter(
      respond: (options) async {
        expect(options.headers.containsKey('Authorization'), isFalse);
        if (options.method == 'GET') {
          return FixtureAdapter.json({'available': true});
        }
        expect(options.path, '/v8/members');
        return switch (++submits) {
          1 => pending.future,
          2 => FixtureAdapter.json(
            envelope(400, message: '이메일을 확인해 주세요.'),
            400,
          ),
          3 => FixtureAdapter.json(
            envelope(409, message: '이미 사용 중인 이메일입니다.'),
            409,
          ),
          _ => FixtureAdapter.json(
            envelope(
              201,
              result: {
                'memberId': 42,
                'email': 'fan@example.com',
                'nickname': '영화팬',
              },
            ),
            201,
          ),
        };
      },
    );
    final router = await pumpApp(
      tester,
      '/login',
      backend: backend,
      storage: storage,
    );
    await _tap(tester, find.text('회원가입'));
    await tester.enterText(_key('nicknameField'), '영화팬');
    await tester.enterText(_key('emailField'), 'fan@example.com');
    await tester.enterText(_key('passwordField'), 'Testpass1!');
    await _tap(tester, _key('termsCheckbox'));
    expect(
      tester.widget<ElevatedButton>(_button('signUpButton')).onPressed,
      isNull,
    );
    await _tap(tester, _button('nicknameCheckButton'));
    await _tap(tester, _button('emailCheckButton'));
    await _tap(tester, _button('signUpButton'), wait: false);
    await tester.binding.handlePopRoute();
    expect(router.state.uri.path, '/signup');
    expect(submits, 1);
    pending.complete(
      FixtureAdapter.json(envelope(400, message: '비밀번호 형식을 확인해 주세요.'), 400),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(_key('passwordField')).forceErrorText,
      '비밀번호 형식을 확인해 주세요.',
    );
    await tester.enterText(_key('passwordField'), 'Changed1!');
    await tester.pump();
    await _tap(tester, _button('signUpButton'));
    expect(find.widgetWithText(SnackBar, '이메일을 확인해 주세요.'), findsOneWidget);
    await _tap(tester, _button('signUpButton'));
    expect(find.widgetWithText(SnackBar, '이미 사용 중인 이메일입니다.'), findsOneWidget);
    await _tap(tester, _button('signUpButton'));
    expect(router.state.uri.path, '/login');
    expect(storage.writes, 0);
  });

  testWidgets('v8 등록·수정·삭제 결과로 현재 세션 목록을 갱신한다', (tester) async {
    var posts = 0;
    var patches = 0;
    var deletes = 0;
    final backend = FixtureAdapter(
      respond: (options) async {
        expect(options.headers['Authorization'], 'Bearer test-token');
        if (options.path == '/v8/members/me') {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        if (options.path == '/v8/favorites/550') {
          return FixtureAdapter.json(
            envelope(200, result: {'isFavorite': true}),
          );
        }
        expect(options.uri.queryParameters, isEmpty);
        switch (options.method) {
          case 'POST':
            expect(options.path, '/v8/ratings');
            expect(options.data, {
              'movieId': 550,
              'score': 4,
              'comment': '좋았어요',
            });
            if (++posts == 1) {
              return FixtureAdapter.json(
                envelope(409, code: 'RATING409_1', message: '이미 남긴 평점입니다.'),
                409,
              );
            }
            return FixtureAdapter.json(
              envelope(201, result: ratingJson(71, 550, '좋았어요', score: 4)),
              201,
            );
          case 'PATCH':
            expect(options.path, '/v8/ratings/71');
            expect(options.data, {'score': 4, 'comment': null});
            if (++patches == 1) {
              return FixtureAdapter.json(
                envelope(403, code: 'RATING403_1', message: '다른 회원의 평점입니다.'),
                403,
              );
            }
            return FixtureAdapter.json(
              envelope(200, result: ratingJson(71, 550, null, score: 4)),
            );
          case 'DELETE':
            expect(options.path, '/v8/ratings/71');
            deletes++;
            return FixtureAdapter.json(envelope(200));
          default:
            throw StateError('Unexpected public ratings fetch');
        }
      },
    );
    final router = await pumpApp(
      tester,
      '/movies/550',
      backend: backend,
      signedIn: true,
    );
    await _tap(tester, _key('openRatingDialog'));
    final confirm = _button('submitRatingButton');
    expect(tester.widget<ElevatedButton>(confirm).onPressed, isNull);
    final stars = _key('ratingInput');
    await tester.enterText(_key('ratingCommentField'), ' 좋았어요 ');
    await tester.tapAt(
      tester.getTopLeft(stars) + Offset(tester.getSize(stars).width * .7, 20),
    );
    await tester.pumpAndSettle();
    await _tap(tester, confirm);
    expect(find.widgetWithText(SnackBar, '이미 남긴 평점입니다.'), findsOneWidget);
    expect(_key('ratingCommentField'), findsNothing);
    await _tap(tester, _key('openRatingDialog'));
    await tester.enterText(_key('ratingCommentField'), ' 좋았어요 ');
    await tester.tapAt(
      tester.getTopLeft(stars) + Offset(tester.getSize(stars).width * .7, 20),
    );
    await tester.pumpAndSettle();
    await _tap(tester, confirm);
    expect(find.text('내 평점 4점'), findsOneWidget);
    await _tap(tester, _key('openRatingDialog'));
    expect(router.state.uri.path, '/my/ratings');
    expect(find.text('영화 550'), findsOneWidget);
    expect(find.text('좋았어요'), findsOneWidget);
    await _tap(tester, _key('editRating-71'));
    expect(
      tester.widget<MovieRatingInput>(find.byType(MovieRatingInput)).rating,
      4,
    );
    expect(
      tester.widget<TextField>(_key('ratingCommentField')).controller!.text,
      '좋았어요',
    );
    await tester.enterText(_key('ratingCommentField'), '');
    await _tap(tester, confirm);
    expect(find.widgetWithText(SnackBar, '다른 회원의 평점입니다.'), findsOneWidget);
    expect(router.state.uri.path, '/my/ratings');
    await _tap(tester, confirm);
    expect(find.text('좋았어요'), findsNothing);
    await _tap(tester, _key('deleteRating-71'));
    await _tap(tester, find.text('취소'));
    expect(deletes, 0);
    await _tap(tester, _key('deleteRating-71'));
    await _tap(tester, find.text('삭제'));
    expect(deletes, 1);
    expect(find.text('현재 세션에서 등록한 평점이 없습니다.'), findsOneWidget);
    expect(
      backend.requests.where(
        (r) => r.path.contains('/members/') && r.path.endsWith('/ratings'),
      ),
      isEmpty,
    );
  });

  testWidgets('다중 삭제 중 오버레이를 띄우고 실패한 항목만 유지한다', (tester) async {
    final pending = Completer<ResponseBody>();
    var fail = true;
    final backend = FixtureAdapter(
      respond: (options) async {
        if (options.path == '/v8/members/me') {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        if (options.path.endsWith('/71')) return pending.future;
        if (fail) {
          return FixtureAdapter.json(envelope(403, code: 'RATING403_1'), 403);
        }
        return FixtureAdapter.json(envelope(200));
      },
    );
    final router = await pumpApp(
      tester,
      '/my/ratings',
      backend: backend,
      signedIn: true,
    );
    final auth = tester.element(find.text('내가 등록한 평점')).read<AuthViewModel>();
    for (final id in [71, 72]) {
      auth.storeRating(
        auth.sessionVersion,
        RatingDto.fromJson(ratingJson(id, 550 + id, '코멘트')),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('영화 #621'), findsOneWidget);
    await _tap(tester, find.text('편집'));
    await _tap(tester, _key('selectRating-71'));
    await _tap(tester, _key('selectRating-72'));
    await _tap(tester, find.text('선택한 2개 삭제'));
    await _tap(tester, find.text('삭제'), wait: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.bySemanticsLabel('평점 삭제 중'), findsOneWidget);
    await tester.binding.handlePopRoute();
    expect(router.state.uri.path, '/my/ratings');
    pending.complete(FixtureAdapter.json(envelope(200)));
    await tester.pumpAndSettle();
    expect(_key('selectRating-71'), findsNothing);
    expect(tester.widget<Checkbox>(_key('selectRating-72')).value, isTrue);
    expect(find.textContaining('1개를 삭제했고 1개를 삭제하지 못했습니다.'), findsOneWidget);
    fail = false;
    await _tap(tester, find.text('선택한 1개 삭제'));
    await _tap(tester, find.text('삭제'));
    expect(find.text('현재 세션에서 등록한 평점이 없습니다.'), findsOneWidget);
  });
}
