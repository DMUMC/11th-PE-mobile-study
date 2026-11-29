import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/favorite_models.dart';

/// MovieLog 즐겨찾기 API(/v8/favorites)와 영화 기록(/v8/movie-records).
/// 보호용 Dio(AuthInterceptor 포함)를 주입받는다. memberId는 보내지 않는다(JWT로 구분).
/// 즐겨찾기 API에는 page 파라미터가 없다.
class FavoriteApiService {
  FavoriteApiService(this._dio);

  final Dio _dio;

  T _result<T>(Object? data, T Function(Object? value) parse) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('응답 형식이 올바르지 않습니다.');
    }
    final body = CommonResponse<T>.fromJson(data, parse);
    final result = body.result;
    if (result == null) throw const FormatException('result가 없습니다.');
    return result;
  }

  /// 등록: 201, result에 FavoriteResponseDto
  Future<FavoriteResponseDto> addFavorite({required int movieId}) async {
    final response = await _dio.post(
      '/v8/favorites',
      data: {'movieId': movieId},
    );
    return _result(response.data, FavoriteResponseDto.fromJson);
  }

  /// 내 목록: 200, result가 배열. 없으면 []
  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    final response = await _dio.get('/v8/favorites');
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('응답 형식이 올바르지 않습니다.');
    }
    final body = CommonResponse<List<FavoriteResponseDto>>.fromJson(
      data,
      (value) =>
          (value as List<dynamic>).map(FavoriteResponseDto.fromJson).toList(),
    );
    return body.result ?? const [];
  }

  /// 특정 영화 여부: 응답에 movieId가 없어 요청한 값을 함께 넘긴다.
  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async {
    final response = await _dio.get('/v8/favorites/$movieId');
    return _result(
      response.data,
      (value) => FavoriteCheckDto.fromJson(value, movieId: movieId),
    );
  }

  /// 해제: 200, result null (평점 삭제와 마찬가지로 body를 DTO로 파싱하지 않는다)
  Future<void> deleteFavorite({required int movieId}) async {
    await _dio.delete('/v8/favorites/$movieId');
  }

  /// (Challenge) 평점 + 즐겨찾기 한 번에 저장. 서버가 한 트랜잭션으로 처리한다.
  Future<MovieRecordResult> createMovieRecord(
    CreateMovieRecordRequest request,
  ) async {
    final response = await _dio.post(
      '/v8/movie-records',
      data: request.toJson(),
    );
    return _result(response.data, MovieRecordResult.fromJson);
  }
}
