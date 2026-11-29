import 'package:dio/dio.dart';

import 'favorite_api_service.dart';
import 'session.dart';

class RatingDto {
  final int id, movieId;
  final int score;
  final String? comment;
  const RatingDto({
    required this.id,
    required this.movieId,
    required this.score,
    this.comment,
  });
  factory RatingDto.fromJson(Map j) => RatingDto(
    id: (j['id'] ?? j['ratingId']) as int,
    movieId: j['movieId'] as int,
    score: (j['score'] as num).toInt(),
    comment: j['comment'] as String?,
  );
}

class MovieRecordRequest {
  final int movieId, score;
  final String? comment;
  final bool addToFavorites;
  const MovieRecordRequest(
    this.movieId,
    this.score,
    this.comment,
    this.addToFavorites,
  );
  Map<String, dynamic> toJson() => {
    'movieId': movieId,
    'score': score,
    if (comment?.trim().isNotEmpty == true) 'comment': comment!.trim(),
    'addToFavorites': addToFavorites,
  };
}

class MovieRecordResponse {
  final RatingDto rating;
  final FavoriteResponseDto? favorite;
  const MovieRecordResponse(this.rating, this.favorite);
}

abstract interface class RecordGateway {
  Future<RatingDto> save(
    MovieRecordRequest request, {
    required bool alreadyFavorite,
  });
  Future<RatingDto> update(RatingDto current, int score, String? comment);
}

class MovieRecordApiService implements RecordGateway {
  final Dio dio;
  final String prefix;
  MovieRecordApiService(this.dio, {this.prefix = '/v8'});
  Future<MovieRecordResponse> create(MovieRecordRequest request) async {
    try {
      final data = unwrap(
        await dio.post('$prefix/movie-records', data: request.toJson()),
      ) as Map;
      return MovieRecordResponse(
        RatingDto.fromJson(data['rating'] as Map),
        data['favorite'] == null
            ? null
            : FavoriteResponseDto.fromJson(data['favorite'] as Map),
      );
    } catch (e) {
      throw apiFailure(e);
    }
  }

  @override
  Future<RatingDto> save(
    MovieRecordRequest request, {
    required bool alreadyFavorite,
  }) async {
    if (!alreadyFavorite) return (await create(request)).rating;
    try {
      final data = request.toJson()..remove('addToFavorites');
      return RatingDto.fromJson(
        unwrap(await dio.post('$prefix/ratings', data: data)) as Map,
      );
    } catch (e) {
      throw apiFailure(e);
    }
  }

  @override
  Future<RatingDto> update(
    RatingDto current,
    int score,
    String? comment,
  ) async {
    try {
      return RatingDto.fromJson(
        unwrap(
          await dio.patch(
            '$prefix/ratings/${current.id}',
            data: {
              'score': score,
              if (comment != null) 'comment': comment.trim(),
            },
          ),
        ) as Map,
      );
    } catch (e) {
      throw apiFailure(e);
    }
  }
}
