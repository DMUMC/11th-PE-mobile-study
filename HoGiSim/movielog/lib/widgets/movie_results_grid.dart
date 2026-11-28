import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/models/tmdb_genre_dto.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../view_models/paged_movies_view_model.dart';
import 'movie_card.dart';
import 'movie_page_footer.dart';

class MovieResultsGrid extends StatelessWidget {
  const MovieResultsGrid({
    required this.movies,
    required this.model,
    this.genres = const [],
    this.automatic = false,
    this.controller,
    super.key,
  });

  final List<TmdbMovieDto> movies;
  final PagedMoviesViewModel model;
  final List<TmdbGenreDto> genres;
  final ScrollController? controller;
  final bool automatic;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: constraints.maxWidth >= 900
                  ? 5
                  : constraints.maxWidth >= 600
                  ? 3
                  : 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 22,
              childAspectRatio: .57,
            ),
            itemCount: movies.length,
            itemBuilder: (context, index) {
              final movie = movies[index];
              return MovieCard(
                movie: movie,
                genres: genres,
                onTap: () => context.push('/movies/${movie.id}', extra: movie),
              );
            },
          ),
        ),
        SliverToBoxAdapter(
          child: MoviePageFooter(model: model, automatic: automatic),
        ),
      ],
    ),
  );
}
