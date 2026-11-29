import 'package:dio/dio.dart';

import 'session.dart';

class FavoriteResponseDto {
  final int movieId;
  const FavoriteResponseDto(this.movieId);
  factory FavoriteResponseDto.fromJson(Map j) =>
      FavoriteResponseDto((j['movieId'] as num).toInt());
}

abstract interface class FavoriteGateway {
  Future<List<FavoriteResponseDto>> list();
  Future<bool> check(int movieId);
  Future<void> add(int movieId);
  Future<void> remove(int movieId);
}

class FavoriteApiService implements FavoriteGateway {
  final Dio dio;
  final String prefix;
  FavoriteApiService(this.dio, {this.prefix = '/v8'});
  @override
  Future<List<FavoriteResponseDto>> list() async {
    try {
      final data = unwrap(await dio.get('$prefix/favorites'));
      final values = data is Map ? data['favorites'] as List : data as List;
      return values.map((j) => FavoriteResponseDto.fromJson(j as Map)).toList();
    } catch (e) {
      throw apiFailure(e);
    }
  }

  @override
  Future<bool> check(int movieId) async {
    try {
      final data = unwrap(await dio.get('$prefix/favorites/$movieId'));
      if (data is bool) return data;
      final value = (data as Map)['favorite'] ?? data['isFavorite'];
      if (value is! bool) {
        throw const ApiFailure('FORMAT', '즐겨찾기 여부 응답을 확인해주세요.');
      }
      return value;
    } catch (e) {
      throw apiFailure(e);
    }
  }

  @override
  Future<void> add(int movieId) async {
    try {
      unwrap(await dio.post('$prefix/favorites', data: {'movieId': movieId}));
    } catch (e) {
      throw apiFailure(e);
    }
  }

  @override
  Future<void> remove(int movieId) async {
    try {
      unwrap(await dio.delete('$prefix/favorites/$movieId'));
    } catch (e) {
      throw apiFailure(e);
    }
  }
}
