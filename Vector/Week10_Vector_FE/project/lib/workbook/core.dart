import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../models/movie.dart';

class ApiError implements Exception {
  final String code, message;
  final int? status;
  const ApiError(this.code, this.message, [this.status]);
}

ApiError apiError(Object error) {
  if (error is ApiError) return error;
  if (error is DioException) {
    final d = error.response?.data;
    final info = d is Map
        ? (d['status'] is Map ? d['status'] as Map : d)
        : const {};
    return ApiError(
      info['code']?.toString() ?? 'NETWORK',
      info['message']?.toString() ?? '네트워크 연결을 확인하고 다시 시도해주세요.',
      error.response?.statusCode,
    );
  }
  return const ApiError('FORMAT', '응답을 읽지 못했습니다. 다시 시도해주세요.');
}

Object? result(Response<dynamic> response) {
  final d = response.data;
  if (d is Map && d['status'] is Map && d['status']['isSuccess'] == false) {
    throw ApiError(
      d['status']['code'].toString(),
      d['status']['message'].toString(),
    );
  }
  return d is Map && d.containsKey('result') ? d['result'] : d;
}

abstract interface class TokenStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  const SecureTokenStorage();
  static const storage = FlutterSecureStorage();
  @override
  Future<String?> read() => storage.read(key: 'movielog.accessToken');
  @override
  Future<void> write(String value) =>
      storage.write(key: 'movielog.accessToken', value: value);
  @override
  Future<void> clear() => storage.delete(key: 'movielog.accessToken');
}

enum AuthStatus {
  initializing,
  loggedOut,
  loggingIn,
  loggedIn,
  verificationFailed,
}

enum MemberStatus { idle, loading, loaded, error }

class AuthViewModel extends ChangeNotifier {
  final Dio publicDio, authDio;
  final TokenStorage storage;
  final String prefix;
  AuthViewModel(
    this.publicDio,
    this.authDio,
    this.storage, {
    this.prefix = '/v7',
  });
  AuthStatus status = AuthStatus.initializing;
  MemberStatus memberStatus = MemberStatus.idle;
  String? token, error;
  Map<String, dynamic>? member;
  int generation = 0;
  bool expired = false;
  Future<void> _queue = Future.value();
  Future<void> _persist(Future<void> Function() action) {
    final f = _queue.then((_) => action());
    _queue = f.catchError((Object _) {});
    return f;
  }

  Future<void> restore() async {
    final g = ++generation;
    member = null;
    status = AuthStatus.initializing;
    error = null;
    notifyListeners();
    try {
      await _queue;
      final saved = await storage.read();
      if (g != generation) return;
      token = saved;
      if (saved == null || saved.isEmpty) {
        status = AuthStatus.loggedOut;
      } else {
        final m = Map<String, dynamic>.from(
          result(await authDio.get('$prefix/members/me')) as Map,
        );
        if (g != generation) return;
        member = m;
        memberStatus = MemberStatus.loaded;
        status = AuthStatus.loggedIn;
      }
    } catch (e) {
      if (g != generation) return;
      error = apiError(e).message;
      status = AuthStatus.verificationFailed;
    }
    if (g == generation) notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final g = ++generation;
    member = null;
    token = null;
    expired = false;
    status = AuthStatus.loggingIn;
    error = null;
    notifyListeners();
    try {
      final d = result(
        await publicDio.post(
          '$prefix/auth/login',
          data: {'email': email.trim(), 'password': password},
        ),
      ) as Map;
      final value = d['accessToken'] as String;
      if (g != generation) return;
      await _persist(() async {
        if (g == generation) await storage.write(value);
      });
      if (g != generation) return;
      token = value;
      memberStatus = MemberStatus.idle;
      status = AuthStatus.loggedIn;
    } catch (e) {
      if (g != generation) return;
      error = apiError(e).message;
      status = AuthStatus.loggedOut;
    }
    if (g == generation) notifyListeners();
  }

  Future<void> loadMember() async {
    if (status != AuthStatus.loggedIn || memberStatus == MemberStatus.loading) {
      return;
    }
    final g = generation;
    memberStatus = MemberStatus.loading;
    notifyListeners();
    try {
      final m = Map<String, dynamic>.from(
        result(await authDio.get('$prefix/members/me')) as Map,
      );
      if (g != generation) return;
      member = m;
      memberStatus = MemberStatus.loaded;
    } catch (e) {
      if (g != generation) return;
      error = apiError(e).message;
      memberStatus = MemberStatus.error;
    }
    if (g == generation) notifyListeners();
  }

  Future<void> updateNickname(String name) async {
    final value = name.trim();
    if (value.runes.length < 2 || value.runes.length > 12) {
      throw const ApiError('COMMON400', '닉네임은 2~12자로 입력해주세요.');
    }
    final g = generation;
    try {
      final m = Map<String, dynamic>.from(
        result(
          await authDio.patch('$prefix/members/me', data: {'nickname': value}),
        ) as Map,
      );
      if (g != generation) return;
      member = m;
      notifyListeners();
    } catch (e) {
      throw apiError(e);
    }
  }

  Future<void> logout({bool sessionExpired = false}) async {
    ++generation;
    token = null;
    member = null;
    memberStatus = MemberStatus.idle;
    status = AuthStatus.loggedOut;
    expired = sessionExpired;
    error = null;
    notifyListeners();
    await _persist(storage.clear);
  }

  Future<void> expire(int g) async {
    if (g == generation && status != AuthStatus.loggedOut) {
      await logout(sessionExpired: true);
    }
  }

  bool consumeExpiry() {
    final value = expired;
    expired = false;
    return value;
  }
}

class AuthInterceptor extends Interceptor {
  final AuthViewModel auth;
  AuthInterceptor(this.auth);
  static const expiredCodes = {'AUTH401_2', 'AUTH401_3', 'AUTH401_4'};
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['generation'] = auth.generation;
    if (auth.token != null) {
      options.headers['Authorization'] = 'Bearer ${auth.token}';
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) async {
    final d = response.data;
    final info = d is Map
        ? (d['status'] is Map ? d['status'] as Map : d)
        : const {};
    if (expiredCodes.contains(info['code'])) {
      await auth.expire(response.requestOptions.extra['generation'] as int);
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (expiredCodes.contains(apiError(err).code)) {
      await auth.expire(err.requestOptions.extra['generation'] as int);
    }
    handler.next(err);
  }
}

class RatingDto {
  final int id, movieId, score;
  final String? comment;
  const RatingDto(this.id, this.movieId, this.score, [this.comment]);
  factory RatingDto.fromJson(Map d) => RatingDto(
    (d['id'] ?? d['ratingId']) as int,
    d['movieId'] as int,
    (d['score'] as num).toInt(),
    d['comment'] as String?,
  );
}

abstract interface class MemberGateway {
  Future<List<int>> favorites();
  Future<bool> isFavorite(int id);
  Future<void> addFavorite(int id);
  Future<void> removeFavorite(int id);
  Future<RatingDto> saveRating(
    int movieId,
    int score,
    String? comment, {
    required bool alreadyFavorite,
    required bool addToFavorites,
    required bool combined,
  });
  Future<List<RatingDto>> ratings(int memberId);
  Future<RatingDto> updateRating(RatingDto rating, int score, String? comment);
  Future<void> deleteRating(int id);
}

class MemberApiService implements MemberGateway {
  final Dio publicDio, authDio;
  final String prefix;
  MemberApiService(this.publicDio, this.authDio, {this.prefix = '/v8'});
  Future<Object?> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool public = false,
  }) async {
    try {
      return result(
        await (public ? publicDio : authDio).request(
          '$prefix$path',
          data: body,
          options: Options(method: method),
        ),
      );
    } catch (e) {
      throw apiError(e);
    }
  }

  @override
  Future<List<int>> favorites() async {
    final d = await _request('GET', '/favorites');
    final list = d is Map ? d['favorites'] as List : d as List;
    return list.map((e) => (e['movieId'] as num).toInt()).toList();
  }

  @override
  Future<bool> isFavorite(int id) async {
    final d = await _request('GET', '/favorites/$id');
    if (d is bool) return d;
    return ((d as Map)['favorite'] ?? d['isFavorite']) as bool;
  }

  @override
  Future<void> addFavorite(int id) async {
    await _request('POST', '/favorites', body: {'movieId': id});
  }

  @override
  Future<void> removeFavorite(int id) async {
    await _request('DELETE', '/favorites/$id');
  }

  @override
  Future<List<RatingDto>> ratings(int memberId) async {
    final d = await _request('GET', '/members/$memberId/ratings', public: true);
    final list = d is Map ? d['ratings'] as List : d as List;
    return list.map((j) => RatingDto.fromJson(j as Map)).toList();
  }

  @override
  Future<RatingDto> saveRating(
    int movieId,
    int score,
    String? comment, {
    required bool alreadyFavorite,
    required bool addToFavorites,
    required bool combined,
  }) async {
    final useRecord = combined && !alreadyFavorite;
    final d = await _request(
      'POST',
      useRecord ? '/movie-records' : '/ratings',
      body: {
        'movieId': movieId,
        'score': score,
        if (comment?.trim().isNotEmpty == true) 'comment': comment!.trim(),
        if (useRecord) 'addToFavorites': addToFavorites,
      },
    );
    return RatingDto.fromJson(
      useRecord ? (d as Map)['rating'] as Map : d as Map,
    );
  }

  @override
  Future<RatingDto> updateRating(
    RatingDto rating,
    int score,
    String? comment,
  ) async => RatingDto.fromJson(
    await _request(
      'PATCH',
      '/ratings/${rating.id}',
      body: {'score': score, if (comment != null) 'comment': comment.trim()},
    ) as Map,
  );
  @override
  Future<void> deleteRating(int id) async {
    await _request('DELETE', '/ratings/$id');
  }
}

class MoviePage {
  final List<Movie> movies;
  final int page, totalPages;
  const MoviePage(this.movies, this.page, this.totalPages);
}

abstract interface class Catalog {
  Future<MoviePage> page(int page, {int? genre, String? query});
  Future<Movie> movie(int id);
}

class TmdbCatalog implements Catalog {
  final http.Client client;
  final String token;
  TmdbCatalog(this.token, {http.Client? client})
    : client = client ?? http.Client();
  Future<Map<String, dynamic>> _get(Uri uri) async {
    if (token.isEmpty) {
      throw const ApiError('CONFIG', 'TMDB_READ_ACCESS_TOKEN을 설정해주세요.');
    }
    try {
      final r = await client
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) {
        throw const ApiError('TMDB', '영화 정보를 불러오지 못했어요.');
      }
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (e) {
      throw apiError(e);
    }
  }

  @override
  Future<MoviePage> page(int page, {int? genre, String? query}) async {
    if (page < 1 || page > 500) throw const ApiError('PAGE', '페이지 범위를 확인해주세요.');
    final term = query?.trim();
    if (query != null && term!.isEmpty) return MoviePage(const [], page, 0);
    final uri = Uri.https(
      'api.themoviedb.org',
      query == null ? '/3/discover/movie' : '/3/search/movie',
      {
        'page': '$page',
        'language': 'ko-KR',
        'include_adult': 'false',
        if (query == null) 'sort_by': 'popularity.desc',
        if (genre != null && query == null) 'with_genres': '$genre',
        if (query != null) 'query': term!,
      },
    );
    final d = await _get(uri);
    if (d['page'] != page) throw const ApiError('FORMAT', '페이지 응답을 확인해주세요.');
    return MoviePage(
      (d['results'] as List)
          .map((j) => Movie.fromJson(Map<String, dynamic>.from(j as Map)))
          .toList(),
      page,
      (d['total_pages'] as num).toInt().clamp(0, 500),
    );
  }

  @override
  Future<Movie> movie(int id) async {
    final d = await _get(
      Uri.https('api.themoviedb.org', '/3/movie/$id', {'language': 'ko-KR'}),
    );
    if (d['id'] != id) throw const ApiError('FORMAT', '영화 ID를 확인해주세요.');
    return Movie.fromJson(d);
  }

  void close() => client.close();
}

class PagedMoviesViewModel extends ChangeNotifier {
  final Catalog catalog;
  PagedMoviesViewModel(this.catalog);
  List<Movie> items = [];
  int page = 0, totalPages = 0, generation = 0;
  int? genre;
  String? query, error, nextError;
  bool loadingFirst = false,
      loadingNext = false,
      started = false,
      _disposed = false;
  bool get hasMore => page > 0 && page < totalPages;
  Future<void> reset({int? genre, String? query, bool fetch = true}) async {
    ++generation;
    this.genre = genre;
    this.query = query?.trim();
    items = [];
    page = 0;
    totalPages = 0;
    error = null;
    nextError = null;
    loadingFirst = false;
    loadingNext = false;
    started = fetch;
    notifyListeners();
    if (fetch && (query == null || this.query!.isNotEmpty)) await _load(1);
  }

  Future<void> retry() => _load(1);
  Future<void> next() async {
    if (hasMore && !loadingFirst && !loadingNext) await _load(page + 1);
  }

  Future<void> _load(int target) async {
    if (_disposed || loadingFirst || loadingNext) return;
    final g = generation;
    if (target == 1) {
      loadingFirst = true;
      error = null;
    } else {
      loadingNext = true;
      nextError = null;
    }
    notifyListeners();
    try {
      final d = await catalog.page(target, genre: genre, query: query);
      if (_disposed || g != generation) return;
      final seen = items.map((e) => e.id).toSet();
      items = [...items, ...d.movies.where((e) => seen.add(e.id))];
      page = d.page;
      totalPages = d.totalPages;
    } catch (_) {
      if (_disposed || g != generation) return;
      if (target == 1) {
        error = '영화를 불러오지 못했어요.';
      } else {
        nextError = '다음 페이지를 불러오지 못했어요.';
      }
    } finally {
      if (!_disposed && g == generation) {
        loadingFirst = false;
        loadingNext = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++generation;
    super.dispose();
  }
}

class FavoriteItem {
  final int id;
  final Movie? movie;
  const FavoriteItem(this.id, this.movie);
}

class FavoritesViewModel extends ChangeNotifier {
  final AuthViewModel auth;
  final MemberGateway api;
  final Catalog catalog;
  FavoritesViewModel(this.auth, this.api, this.catalog) {
    _session = auth.generation;
    auth.addListener(_changed);
  }
  List<FavoriteItem> items = [];
  bool loading = false, _disposed = false;
  String? error;
  int _session = 0, generation = 0;
  final retrying = <int>{};
  bool _valid(int g, int s) =>
      !_disposed &&
      g == generation &&
      s == auth.generation &&
      auth.status == AuthStatus.loggedIn;
  void _changed() {
    if (_session == auth.generation && auth.status == AuthStatus.loggedIn) {
      return;
    }
    _session = auth.generation;
    ++generation;
    items = [];
    loading = false;
    error = null;
    retrying.clear();
    notifyListeners();
  }

  Future<void> load() async {
    if (_disposed || auth.status != AuthStatus.loggedIn) return;
    final g = ++generation, s = auth.generation;
    loading = true;
    error = null;
    retrying.clear();
    notifyListeners();
    try {
      final ids = await api.favorites();
      if (!_valid(g, s)) return;
      final rows = await Future.wait(
        ids.toSet().map((id) async {
          try {
            return FavoriteItem(id, await catalog.movie(id));
          } catch (_) {
            return FavoriteItem(id, null);
          }
        }),
      );
      if (!_valid(g, s)) return;
      items = rows;
    } catch (e) {
      if (!_valid(g, s)) return;
      items = [];
      error = apiError(e).message;
    } finally {
      if (_valid(g, s)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> retryMovie(int id) async {
    if (_disposed || retrying.contains(id)) return;
    final g = generation, s = auth.generation;
    retrying.add(id);
    notifyListeners();
    try {
      final m = await catalog.movie(id);
      if (_valid(g, s)) {
        items = [
          for (final item in items) item.id == id ? FavoriteItem(id, m) : item,
        ];
      }
    } catch (_) {
    } finally {
      if (_valid(g, s)) {
        retrying.remove(id);
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    ++generation;
    auth.removeListener(_changed);
    super.dispose();
  }
}
