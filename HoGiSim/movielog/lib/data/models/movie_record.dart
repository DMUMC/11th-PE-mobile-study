import 'favorite_dto.dart';
import 'rating_dto.dart';
import 'rating_request.dart';

class CreateMovieRecordRequest {
  const CreateMovieRecordRequest(this.rating, {required this.addToFavorites});

  final CreateRatingRequest rating;
  final bool addToFavorites;

  Map<String, dynamic> toJson() => {
    ...rating.toJson(),
    'addToFavorites': addToFavorites,
  };
}

class MovieRecordDto {
  const MovieRecordDto({required this.rating, required this.favorite});

  final RatingDto rating;
  final FavoriteDto? favorite;

  factory MovieRecordDto.fromJson(Object? data) {
    if (data case {
      'rating': final Map<String, dynamic> rating,
      'favorite': final Object? favorite,
    }) {
      return MovieRecordDto(
        rating: RatingDto.fromJson(rating),
        favorite: favorite == null ? null : FavoriteDto.fromJson(favorite),
      );
    }
    throw const FormatException('영화 기록 응답 형식이 올바르지 않습니다.');
  }
}
