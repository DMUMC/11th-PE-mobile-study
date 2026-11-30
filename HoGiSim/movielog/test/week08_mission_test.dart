import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/core/network/auth_interceptor.dart';
import 'package:movielog/data/models/rating_dto.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:provider/provider.dart';

import 'support/tmdb_fixture.dart';
import 'support/workbook_fixture.dart';

Finder _key(String value) => find.byKey(ValueKey(value));
Finder _button(String key) =>
    find.descendant(of: _key(key), matching: find.byType(ElevatedButton));
const _me = '/v8/members/me';

Future<void> _login(WidgetTester tester, {bool remember = false}) async {
  await tester.enterText(_key('loginEmail'), 'fan@example.com');
  await tester.enterText(_key('loginPassword'), 'Fixture1!');
  if (remember) await tester.tap(_key('rememberEmail'));
  await tester.tap(_button('loginSubmit'));
  await tester.pumpAndSettle();
}

ResponseBody _loginResult([String token = 'test-token']) => FixtureAdapter.json(
  envelope(200, result: {'nickname': '영화팬', 'accessToken': token}),
);

ResponseBody _expired() => FixtureAdapter.json(
  envelope(401, code: 'AUTH401_4', message: '토큰이 만료되었습니다.'),
  401,
);

class _FailingWriteStorage extends MemoryTokenStorage {
  @override
  Future<void> writeAccessToken(String value) async =>
      throw StateError('storage unavailable');
}

void main() {
  testWidgets('보안 저장 실패를 로그인 오류로 안내하고 보호 화면을 열지 않는다', (tester) async {
    final storage = _FailingWriteStorage();
    final adapter = FixtureAdapter(
      respond: (options) async {
        expect(options.path, '/v8/auth/login');
        return _loginResult();
      },
    );
    final router = await pumpApp(
      tester,
      '/splash',
      backend: adapter,
      storage: storage,
    );
    await _login(tester);
    expect(router.state.uri.path, '/login');
    expect(find.text('기기에 로그인 정보를 저장하지 못했습니다. 다시 시도해 주세요.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(storage.token, isNull);
    expect(adapter.requests, hasLength(1));
  });

  test('보호 경로와 지정 HTTPS origin만 인증 헤더를 받는다', () async {
    final adapter = FixtureAdapter(
      respond: (options) async => FixtureAdapter.json({}),
    );
    final dio = fixtureClient(adapter);
    dio.interceptors.add(
      AuthInterceptor(
        () => (token: 'fixture', version: 1),
        (_) => fail('No expiry'),
      ),
    );
    await dio.get(_me);
    await dio.post('/v8/ratings');
    await dio.patch('/v8/ratings/71');
    await dio.delete('/v8/ratings/71');
    await dio.get('/v8/favorites');
    await dio.get('/v8/favorites/550');
    await dio.post('/v8/favorites');
    await dio.delete('/v8/favorites/550');
    await dio.post('/v8/movie-records');
    await dio.get('/v7/favorites');
    await dio.get('/v8/favorites/0');
    await dio.patch('/v8/favorites/550');
    await dio.get('/v8/members/42/ratings');
    await dio.post('/v8/auth/login');
    await dio.get('/v8/ratings/71');
    await dio.get(
      'https://api.themoviedb.org/v8/members/me',
      options: Options(headers: {'authorization': 'outside'}),
    );
    await dio.get('http://workbook.devnoco.com/v8/members/me');
    await dio.get('https://workbook.devnoco.com:444/v8/members/me');
    await dio.get('https://example@workbook.devnoco.com/v8/members/me');
    for (final options in adapter.requests.take(9)) {
      expect(options.headers['Authorization'], 'Bearer fixture');
      expect(options.followRedirects, isFalse);
    }
    for (final options in adapter.requests.skip(9)) {
      expect(
        options.headers.keys.map((key) => key.toLowerCase()),
        isNot(contains('authorization')),
      );
    }
    dio.close();
  });

  testWidgets('로그인 실패는 폼에 표시하고 신규 로그인 후 내 정보를 불러온다', (tester) async {
    var loginAttempts = 0;
    var memberAttempts = 0;
    final storage = MemoryTokenStorage();
    final prefs = MemoryEmailPreferences();
    final adapter = FixtureAdapter(
      respond: (options) async {
        if (options.path == '/v8/auth/login') {
          expect(options.headers.containsKey('Authorization'), isFalse);
          expect(options.data, {
            'email': 'fan@example.com',
            'password': 'Fixture1!',
          });
          return ++loginAttempts == 1
              ? FixtureAdapter.json(
                  envelope(
                    401,
                    code: 'AUTH401_1',
                    message: '이메일 또는 비밀번호가 올바르지 않습니다.',
                  ),
                  401,
                )
              : _loginResult();
        }
        expect(options.path, _me);
        expect(options.headers['Authorization'], 'Bearer test-token');
        expect(storage.writes, 1);
        return ++memberAttempts == 1
            ? FixtureAdapter.json(
                envelope(503, message: '지금은 내 정보를 불러올 수 없습니다.'),
                503,
              )
            : FixtureAdapter.json(envelope(200, result: memberJson()));
      },
    );
    final router = await pumpApp(
      tester,
      '/splash',
      backend: adapter,
      storage: storage,
      emailPreferences: prefs,
    );
    await _login(tester);
    expect(router.state.uri.path, '/login');
    expect(find.text('이메일 또는 비밀번호가 올바르지 않습니다.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(storage.deletes, 0);
    await _login(tester, remember: true);
    expect(router.state.uri.path, '/home');
    expect(prefs.email, 'fan@example.com');
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    expect(find.text('지금은 내 정보를 불러올 수 없습니다.'), findsOneWidget);
    expect(storage.token, 'test-token');
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('영화팬'), findsOneWidget);
    expect(find.text('2026.10.10 가입'), findsOneWidget);
    await tester.tap(_key('logoutButton'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/login');
    expect(
      tester.widget<TextFormField>(_key('loginEmail')).controller!.text,
      'fan@example.com',
    );
    expect(
      tester.widget<TextFormField>(_key('loginPassword')).controller!.text,
      isEmpty,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(storage.token, isNull);
    router.go('/my/profile/edit');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/login');
  });

  testWidgets('앱 복원은 GET me 성공 전까지 보호 화면을 열지 않고 실패 시 재시도한다', (tester) async {
    final pending = Completer<ResponseBody>();
    var requests = 0;
    final storage = MemoryTokenStorage('previous-token');
    final adapter = FixtureAdapter(
      respond: (options) async {
        expect(options.headers['Authorization'], 'Bearer previous-token');
        expect(options.path, _me);
        return ++requests == 1
            ? pending.future
            : FixtureAdapter.json(envelope(200, result: memberJson()));
      },
    );
    final router = await pumpApp(
      tester,
      '/my/ratings',
      backend: adapter,
      storage: storage,
      settle: false,
    );
    await tester.pump();
    expect(router.state.uri.path, '/splash');
    expect(_key('mainNavigationBar'), findsNothing);
    pending.complete(FixtureAdapter.json(envelope(503), 503));
    await tester.pumpAndSettle();
    expect(_key('restoreRetryButton'), findsOneWidget);
    expect(storage.token, 'previous-token');
    expect(storage.deletes, 0);
    await tester.tap(_button('restoreRetryButton'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/my/ratings');
    expect(find.text('현재 세션에서 등록한 평점이 없습니다.'), findsOneWidget);
    expect(requests, 2);
  });

  testWidgets('프로필 수정은 중복과 네트워크 실패 시 입력을 보존하고 성공하면 마이페이지를 갱신한다', (
    tester,
  ) async {
    var patches = 0;
    final adapter = FixtureAdapter(
      respond: (options) async {
        expect(options.path, _me);
        if (options.method == 'GET') {
          return FixtureAdapter.json(envelope(200, result: memberJson()));
        }
        expect(options.data, {'nickname': '새닉네임'});
        return switch (++patches) {
          1 => FixtureAdapter.json(
            envelope(409, code: 'MEMBER409_1', message: '이미 사용 중인 닉네임입니다.'),
            409,
          ),
          2 => FixtureAdapter.json(
            envelope(503, message: '저장 연결이 끊겼습니다.'),
            503,
          ),
          _ => FixtureAdapter.json(
            envelope(200, result: memberJson(nickname: '새닉네임')),
          ),
        };
      },
    );
    final router = await pumpApp(
      tester,
      '/my',
      backend: adapter,
      signedIn: true,
    );
    await tester.tap(find.text('프로필 수정'));
    await tester.pumpAndSettle();
    final nickname = _key('profileNickname');
    final save = _button('saveProfileButton');
    await tester.enterText(nickname, '가');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('닉네임은 2~12자여야 합니다.'), findsOneWidget);
    expect(patches, 0);
    await tester.enterText(nickname, '새닉네임');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('변경 사항을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 수정'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(nickname).forceErrorText,
      '이미 사용 중인 닉네임입니다.',
    );
    expect(tester.widget<TextFormField>(nickname).controller!.text, '새닉네임');
    await tester.enterText(nickname, '새닉네임 ');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SnackBar, '저장 연결이 끊겼습니다.'), findsOneWidget);
    expect(router.state.uri.path, '/my/profile/edit');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/my');
    expect(find.text('새닉네임'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'GET'), hasLength(1));
  });

  testWidgets('여러 보호 401의 정리는 한 번만 실행하고 늦은 401과 성공 응답을 새 세션에 적용하지 않는다', (
    tester,
  ) async {
    final first = Completer<ResponseBody>();
    final stale = Completer<ResponseBody>();
    final previousWrite = Completer<ResponseBody>();
    var protectedRequests = 0;
    final adapter = FixtureAdapter(
      respond: (options) async {
        if (options.path == '/v8/auth/login') return _loginResult('next-token');
        if (options.method == 'POST') return previousWrite.future;
        return switch (++protectedRequests) {
          2 => first.future,
          3 => stale.future,
          _ => FixtureAdapter.json(envelope(200, result: memberJson())),
        };
      },
    );
    final storage = MemoryTokenStorage('old-token');
    final protectedDio = fixtureClient(adapter);
    final router = await pumpApp(
      tester,
      '/my',
      backend: adapter,
      storage: storage,
      protectedClient: protectedDio,
    );
    final auth = tester
        .element(find.byType(Scaffold).first)
        .read<AuthViewModel>();
    auth.storeRating(
      auth.sessionVersion,
      RatingDto.fromJson(ratingJson(71, 550, null)),
    );
    await tester.pump();
    final one = protectedDio
        .get(_me)
        .then<Object>((data) => data, onError: (Object error) => error);
    final two = protectedDio
        .get(_me)
        .then<Object>((data) => data, onError: (Object error) => error);
    final pendingWrite = protectedDio
        .post('/v8/ratings')
        .then<Object>((data) => data, onError: (Object error) => error);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    first.complete(_expired());
    await tester.pumpAndSettle();
    expect(await one, isA<DioException>());
    expect(router.state.uri.path, '/login');
    expect(find.text('세션이 만료되었습니다. 다시 로그인해 주세요.'), findsOneWidget);
    expect(storage.deletes, 1);
    expect(auth.ratings, isEmpty);
    await _login(tester);
    expect(router.state.uri.path, '/home');
    expect(storage.token, 'next-token');
    stale.complete(_expired());
    previousWrite.complete(
      FixtureAdapter.json(
        envelope(201, result: ratingJson(99, 550, null)),
        201,
      ),
    );
    await tester.pumpAndSettle();
    expect((await two as DioException).type, DioExceptionType.cancel);
    expect((await pendingWrite as DioException).type, DioExceptionType.cancel);
    expect(storage.token, 'next-token');
    expect(storage.deletes, 1);
    expect(auth.ratings, isEmpty);
  });
}
