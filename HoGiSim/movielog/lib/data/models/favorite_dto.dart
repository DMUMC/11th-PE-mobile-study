class FavoriteDto {
  const FavoriteDto({
    required this.favoriteId,
    required this.movieId,
    required this.createdAt,
  });

  final int favoriteId;
  final int movieId;
  final DateTime createdAt;

  factory FavoriteDto.fromJson(Object? json) {
    if (json
        case {
          'favoriteId': final int id,
          'movieId': final int movie,
          'createdAt': final String date,
        }
        when id > 0 && movie > 0) {
      return FavoriteDto(
        favoriteId: id,
        movieId: movie,
        createdAt: DateTime.parse(date),
      );
    }
    throw const FormatException('즐겨찾기 응답 형식이 올바르지 않습니다.');
  }
}
