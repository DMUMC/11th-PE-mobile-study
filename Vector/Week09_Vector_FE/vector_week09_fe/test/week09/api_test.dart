import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:vector_week01/week09/session.dart';
import 'package:vector_week01/week09/favorite_api_service.dart';
import 'package:vector_week01/week09/movie_record_api_service.dart';
import 'package:vector_week01/services/tmdb_movie_service.dart';

import 'fixtures.dart';

class Adapter implements HttpClientAdapter {
  final FutureOr<ResponseBody> Function(RequestOptions) reply;
  Adapter(this.reply);
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async => reply(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(Object? value, [int status = 200]) =>
    ResponseBody.fromString(
      jsonEncode(value),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
void main() {
  test('favorite requests use bearer, v8 paths, no memberId', () async {
    final auth = signedIn();
    final dio = auth.authDio;
    dio.interceptors.add(AuthInterceptor(auth));
    final calls = <RequestOptions>[];
    dio.httpClientAdapter = Adapter((o) {
      calls.add(o);
      return jsonResponse(
        o.method == 'GET' && o.path == '/v8/favorites'
            ? {
                'result': [
                  {'movieId': 1},
                ],
              }
            : o.method == 'GET'
            ? {
                'result': {'favorite': true},
              }
            : {
                'result': {'movieId': 1},
              },
      );
    });
    final service = FavoriteApiService(dio);
    expect((await service.list()).single.movieId, 1);
    expect(await service.check(1), true);
    await service.add(1);
    await service.remove(1);
    expect(calls.map((o) => o.method), ['GET', 'GET', 'POST', 'DELETE']);
    for (final call in calls) {
      expect(call.headers['Authorization'], 'Bearer test-only');
      expect(call.queryParameters.containsKey('memberId'), false);
      expect(
        (call.data is Map ? call.data as Map : {}).containsKey('memberId'),
        false,
      );
    }
    auth.dispose();
  });
  test('record save sends mandatory boolean and comment; existing favorite uses ratings', () async {
    final dio = Dio();
    final calls = <RequestOptions>[];
    dio.httpClientAdapter = Adapter((o) {
      calls.add(o);
      final rating = {'id': 42, 'movieId': 1, 'score': 4};
      return jsonResponse({
        'result': o.path.endsWith('movie-records')
            ? {'rating': rating, 'favorite': null}
            : rating,
      });
    });
    final service = MovieRecordApiService(dio);
    final value = await service.save(
      const MovieRecordRequest(1, 5, ' 코멘트 ', false),
      alreadyFavorite: false,
    );
    expect(value.score, 4);
    expect(calls.last.path, '/v8/movie-records');
    expect(calls.last.data, {
      'movieId': 1,
      'score': 5,
      'comment': '코멘트',
      'addToFavorites': false,
    });
    await service.save(
      const MovieRecordRequest(1, 5, null, false),
      alreadyFavorite: true,
    );
    expect(calls.last.path, '/v8/ratings');
    expect((calls.last.data as Map).containsKey('addToFavorites'), false);
    await service.update(value, 3, '');
    expect(calls.last.method, 'PATCH');
    expect(calls.last.path, '/v8/ratings/42');
    dio.close();
  });
  test(
    '401 expiry is handled only once per epoch; 403/network retain session',
    () async {
      final auth = signedIn();
      auth.authDio.interceptors.add(AuthInterceptor(auth));
      final service = FavoriteApiService(auth.authDio);
      for (final code in [403, 409]) {
        auth.authDio.httpClientAdapter = Adapter(
          (o) => jsonResponse({
            'status': {'code': 'FORBIDDEN', 'message': 'rejected'},
          }, code),
        );
        await expectLater(service.list(), throwsA(isA<ApiFailure>()));
        expect(auth.status, AuthStatus.loggedIn);
      }
      auth.authDio.httpClientAdapter = Adapter(
        (o) => throw DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
        ),
      );
      await expectLater(service.list(), throwsA(isA<ApiFailure>()));
      expect(auth.status, AuthStatus.loggedIn);
      final epoch = auth.epoch;
      await Future.wait([
        auth.expireForEpoch(epoch),
        auth.expireForEpoch(epoch),
      ]);
      expect(auth.epoch, epoch + 1);
      expect(auth.consumeExpiry(), true);
      expect(auth.consumeExpiry(), false);
      auth.dispose();
    },
  );
  test('stale 401 cannot log out another account', () async {
    final auth = signedIn();
    final old = auth.epoch;
    await auth.logout();
    auth.status = AuthStatus.loggedIn;
    auth.token = 'new';
    await auth.expireForEpoch(old);
    expect(auth.status, AuthStatus.loggedIn);
    auth.dispose();
  });
  test('TMDB page requests use requested page and encode search; blank has no HTTP', () async {
    final uris = <Uri>[];
    final api = TmdbMovieService(
      token: 'test-token',
      client: MockClient((r) async {
        uris.add(r.url);
        return http.Response(
          jsonEncode({
            'page': int.parse(r.url.queryParameters['page']!),
            'total_pages': 3,
            'results': [],
          }),
          200,
        );
      }),
    );
    await api.fetchPage(page: 2, genreId: 18);
    expect(uris.single.queryParameters['page'], '2');
    expect(uris.single.queryParameters['with_genres'], '18');
    await api.fetchPage(page: 1, query: ' 별빛 & 우리 ');
    expect(uris.last.path, '/3/search/movie');
    expect(uris.last.queryParameters['query'], '별빛 & 우리');
    final count = uris.length;
    await api.fetchPage(page: 1, query: '   ');
    expect(uris.length, count);
    api.close();
  });
}
