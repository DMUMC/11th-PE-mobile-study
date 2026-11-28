import 'package:dio/dio.dart';

import '../models/common_response.dart';
import '../models/movie_record.dart';

class MovieRecordApiService {
  MovieRecordApiService(this._dio);
  final Dio _dio;

  Future<MovieRecordDto> create(CreateMovieRecordRequest request) async {
    final response = await _dio.post(
      '/v8/movie-records',
      data: request.toJson(),
    );
    final result = CommonResponse.requireSuccess(
      response,
      201,
      MovieRecordDto.fromJson,
    ).result;
    if (result == null ||
        result.rating.movieId != request.rating.movieId ||
        (request.addToFavorites
            ? result.favorite?.movieId != request.rating.movieId
            : result.favorite != null)) {
      throw const FormatException('영화 기록 저장 결과를 확인하지 못했습니다.');
    }
    return result;
  }
}
