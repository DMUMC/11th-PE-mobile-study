import 'package:dio/dio.dart';

import '../../core/network/api_error.dart';
import '../models/common_response.dart';
import '../models/rating_dto.dart';
import '../models/rating_request.dart';

class RatingApiService {
  RatingApiService(this._publicDio, this._authDio);
  final Dio _publicDio;
  final Dio _authDio;

  Future<List<RatingDto>> fetchMyRatings(
    int memberId, {
    CancelToken? cancelToken,
  }) async {
    final response = await _publicDio.get(
      '/v7/members/$memberId/ratings',
      cancelToken: cancelToken,
    );
    return (response.data as List<dynamic>)
        .map((item) => RatingDto.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<RatingDto> createRating(CreateRatingRequest request) async {
    final response = await _authDio.post('/v7/ratings', data: request.toJson());
    return _rating(response, 201);
  }

  Future<RatingDto> updateRating({
    required int ratingId,
    required int score,
    String? comment,
  }) async {
    final response = await _authDio.patch(
      '/v7/ratings/$ratingId',
      data: {
        'score': validateServerScore(score.toDouble()),
        'comment': comment,
      },
    );
    return _rating(response, 200);
  }

  Future<void> deleteRating(int ratingId) async {
    final response = await _authDio.delete('/v7/ratings/$ratingId');
    if (CommonResponse.requireSuccess(response, 200, (value) => value).result !=
        null) {
      throw const FormatException('삭제 응답을 확인하지 못했습니다.');
    }
  }

  RatingDto _rating(Response<dynamic> response, int status) {
    final result = CommonResponse.requireSuccess(
      response,
      status,
      (value) => RatingDto.fromJson(value as Map<String, dynamic>),
    ).result;
    if (result == null) throw const FormatException('평점 결과가 없습니다.');
    return result;
  }
}

String writeRatingErrorMessage(Object error) =>
    apiErrorMessage(error) ??
    switch (error is DioException ? error.response?.statusCode : null) {
      400 => '별점과 코멘트 형식을 확인해 주세요.',
      403 => '본인이 작성한 평점만 수정하거나 삭제할 수 있습니다.',
      404 => '요청한 평점이 존재하지 않습니다.',
      409 => '이미 이 영화에 평점을 남기셨습니다.',
      _ => '평점 요청에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    };
