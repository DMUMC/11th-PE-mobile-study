import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/favorite_dto.dart';

class FavoriteApiService {
  FavoriteApiService(this._dio);
  final Dio _dio;
  static const _path = '/v8/favorites';

  Future<List<FavoriteDto>> fetchMine({CancelToken? cancelToken}) async {
    final response = await _dio.get(_path, cancelToken: cancelToken);
    final result = CommonResponse.requireSuccess(
      response,
      200,
      (value) =>
          (value as List).map(FavoriteDto.fromJson).toList(growable: false),
    ).result;
    if (result == null) throw const FormatException('즐겨찾기 목록이 없습니다.');
    return result;
  }

  Future<bool> isFavorite(int movieId, {CancelToken? cancelToken}) async {
    final response = await _dio.get(
      '$_path/$movieId',
      cancelToken: cancelToken,
    );
    final result = CommonResponse.requireSuccess(
      response,
      200,
      (value) => (value as Map)['isFavorite'] as bool,
    ).result;
    if (result == null) throw const FormatException('즐겨찾기 상태가 없습니다.');
    return result;
  }

  Future<FavoriteDto> create(int movieId, {CancelToken? cancelToken}) async {
    final response = await _dio.post(
      _path,
      data: {'movieId': movieId},
      cancelToken: cancelToken,
    );
    final result = CommonResponse.requireSuccess(
      response,
      201,
      FavoriteDto.fromJson,
    ).result;
    if (result == null || result.movieId != movieId) {
      throw const FormatException('즐겨찾기 영화가 일치하지 않습니다.');
    }
    return result;
  }

  Future<void> remove(int movieId, {CancelToken? cancelToken}) async {
    final response = await _dio.delete(
      '$_path/$movieId',
      cancelToken: cancelToken,
    );
    if (CommonResponse.requireSuccess(response, 200, (value) => value).result !=
        null) {
      throw const FormatException('즐겨찾기 삭제 응답을 확인하지 못했습니다.');
    }
  }
}
