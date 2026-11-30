import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movielog/core/network/movie_log_client.dart';
import 'package:movielog/core/storage/email_preferences.dart';
import 'package:movielog/core/storage/token_storage.dart';
import 'package:movielog/main.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';

import 'tmdb_fixture.dart';

class MemoryTokenStorage implements TokenStorage {
  MemoryTokenStorage([this.token]);
  String? token;
  int writes = 0;
  int deletes = 0;

  @override
  Future<String?> readAccessToken() async => token;

  @override
  Future<void> writeAccessToken(String value) async {
    token = value;
    writes++;
  }

  @override
  Future<void> deleteAccessToken() async {
    token = null;
    deletes++;
  }
}

class MemoryEmailPreferences implements EmailPreferences {
  String? email;
  @override
  Future<String?> read() async => email;
  @override
  Future<void> save(String? value) async => email = value;
}

Dio fixtureClient(FixtureAdapter adapter) =>
    Dio(BaseOptions(baseUrl: movieLogOrigin))..httpClientAdapter = adapter;

Map<String, Object?> envelope(
  int status, {
  String? code,
  String message = '완료',
  Object? result,
}) => {
  'isSuccess': status < 400,
  'code': code ?? 'COMMON$status',
  'message': message,
  'result': result,
};

Map<String, Object?> memberJson({String nickname = '영화팬'}) => {
  'email': 'fan@example.com',
  'nickname': nickname,
  'createdAt': '2026-10-10T12:00:00',
};

Map<String, dynamic> ratingJson(
  int id,
  int movieId,
  String? comment, {
  int score = 5,
}) => {
  'ratingId': id,
  'movieId': movieId,
  'score': score,
  'comment': comment,
  'createdAt': '2026-09-06T12:14:03.000Z',
};

Future<GoRouter> pumpApp(
  WidgetTester tester,
  String location, {
  FixtureAdapter? backend,
  TmdbMovieService? tmdb,
  Dio? protectedClient,
  MemoryTokenStorage? storage,
  MemoryEmailPreferences? emailPreferences,
  bool signedIn = false,
  bool settle = true,
  Size size = const Size(400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final adapter =
      backend ??
      FixtureAdapter(
        respond: (_) async =>
            FixtureAdapter.json(envelope(200, result: memberJson())),
      );
  await tester.pumpWidget(
    MovieLogApp(
      initialLocation: location,
      genrePreferenceStore: MemoryGenreStore(),
      service: tmdb ?? fixture().service,
      tokenStorage:
          storage ?? MemoryTokenStorage(signedIn ? 'test-token' : null),
      emailPreferences: emailPreferences ?? MemoryEmailPreferences(),
      workbookClient: fixtureClient(adapter),
      protectedClient: protectedClient ?? fixtureClient(adapter),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
      as GoRouter;
}
