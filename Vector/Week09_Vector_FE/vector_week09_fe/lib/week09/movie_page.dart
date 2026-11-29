import '../models/movie.dart';

class MoviePage {
  final List<Movie> movies;
  final int page, totalPages;
  const MoviePage({
    required this.movies,
    required this.page,
    required this.totalPages,
  });
}

abstract interface class PagedMovieService {
  Future<MoviePage> fetchPage({required int page, int? genreId, String? query});
  Future<Movie> fetchMovie(int movieId);
}
