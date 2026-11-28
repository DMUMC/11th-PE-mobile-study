import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/data/services/rating_api_service.dart';

import 'support/tmdb_fixture.dart';
import 'support/workbook_fixture.dart';

void main() {
  testWidgets('두 중복 확인 상태를 독립적으로 갱신하고 오래된 응답은 무시한다', (tester) async {
    final pending = Completer<ResponseBody>();
    final backend = FixtureAdapter(
      respond: (options) async {
        expect(options.method, 'GET');
        expect(options.headers.containsKey('Authorization'), isFalse);
        final value = Uri.decodeComponent(options.path.split('/').last);
        return switch (value) {
          '느린닉네임' => pending.future,
          '중복닉네임' => FixtureAdapter.json({'available': false}),
          'retry@example.com' => FixtureAdapter.json({}, 503),
          'used@example.com' => FixtureAdapter.json({'available': false}),
          _ => FixtureAdapter.json({'available': true}),
        };
      },
    );
    await pumpApp(tester, '/signup', backend: backend);
    final nickname = find.byKey(const Key('nicknameField'));
    final email = find.byKey(const Key('emailField'));
    final nicknameButton = find.byKey(const Key('nicknameCheckButton'));
    final emailButton = find.byKey(const Key('emailCheckButton'));
    ElevatedButton button(Finder finder) => tester.widget<ElevatedButton>(
      find.descendant(of: finder, matching: find.byType(ElevatedButton)),
    );

    expect(button(nicknameButton).onPressed, isNull);
    await tester.enterText(nickname, '느린닉네임');
    await tester.pump();
    await tester.tap(nicknameButton);
    await tester.pump();
    expect(button(nicknameButton).onPressed, isNull);
    expect(
      button(nicknameButton).style!.backgroundColor!
          .resolve({WidgetState.disabled}),
      const Color(0xFF757575),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.enterText(nickname, '  중복닉네임  ');
    await tester.pump();
    await tester.tap(nicknameButton);
    await tester.pumpAndSettle();
    expect(find.text('이미 사용 중인 닉네임입니다.'), findsOneWidget);
    expect(button(nicknameButton).onPressed, isNull);
    pending.complete(FixtureAdapter.json({'available': true}));
    await tester.pumpAndSettle();
    expect(find.text('이미 사용 중인 닉네임입니다.'), findsOneWidget);

    await tester.enterText(nickname, '새닉네임');
    await tester.pump();
    expect(find.text('이미 사용 중인 닉네임입니다.'), findsNothing);
    expect(button(nicknameButton).onPressed, isNotNull);
    await tester.tap(nicknameButton);
    await tester.pumpAndSettle();
    expect(find.text('사용할 수 있는 닉네임입니다.'), findsOneWidget);

    await tester.enterText(nickname, '중복닉네임');
    await tester.pumpAndSettle();
    expect(find.text('사용할 수 있는 닉네임입니다.'), findsNothing);
    expect(find.text('이미 사용 중인 닉네임입니다.'), findsNothing);
    expect(button(nicknameButton).onPressed, isNotNull);

    await tester.enterText(email, 'retry@example.com');
    await tester.pump();
    expect(button(emailButton).onPressed, isNotNull);
    await tester.tap(
      find.descendant(of: emailButton, matching: find.byType(ElevatedButton)),
    );
    await tester.pumpAndSettle();
    expect(find.text('중복 확인에 실패했습니다. 다시 시도해 주세요.'), findsOneWidget);
    expect(button(emailButton).onPressed, isNotNull);

    await tester.enterText(email, 'used@example.com');
    await tester.pump();
    expect(button(emailButton).onPressed, isNotNull);
    await tester.tap(
      find.descendant(of: emailButton, matching: find.byType(ElevatedButton)),
    );
    await tester.pumpAndSettle();
    expect(find.text('이미 사용 중인 이메일입니다.'), findsOneWidget);
    await tester.enterText(email, 'fresh@example.com');
    await tester.pump();
    expect(button(emailButton).onPressed, isNotNull);
    await tester.tap(
      find.descendant(of: emailButton, matching: find.byType(ElevatedButton)),
    );
    await tester.pumpAndSettle();
    expect(find.text('사용할 수 있는 이메일입니다.'), findsOneWidget);
    await tester.enterText(email, 'used@example.com');
    await tester.pumpAndSettle();
    expect(button(emailButton).onPressed, isNotNull);
    expect(find.text('이미 사용 중인 이메일입니다.'), findsNothing);
    expect(backend.requests, hasLength(6));
    expect(
      backend.requests.every(
        (request) => request.path.startsWith('/v8/members/'),
      ),
      isTrue,
    );

    final form = find.byKey(const Key('signUpFormContent'));
    final submit = find.byKey(const Key('signUpButton'));
    expect(tester.getSize(submit).width, tester.getSize(form).width);
    expect(
      tester.getSize(nicknameButton).width,
      lessThan(tester.getSize(submit).width),
    );
  });

  test('공개 평점 조회는 v7 직접 배열을 해석하고 토큰을 붙이지 않는다', () async {
    final backend = FixtureAdapter(
      respond: (options) async {
        expect(options.path, '/v8/members/42/ratings');
        expect(options.method, 'GET');
        expect(options.headers.containsKey('Authorization'), isFalse);
        return FixtureAdapter.json([ratingJson(71, 550, null)]);
      },
    );
    final ratings = await RatingApiService(
      fixtureClient(backend),
      fixtureClient(backend),
    ).fetchMyRatings(42);
    expect(ratings.single.ratingId, 71);
    expect(ratings.single.movieId, 550);
  });
}
