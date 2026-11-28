import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../data/models/tmdb_genre_dto.dart';
import '../view_models/movie_detail_view_model.dart';
import '../view_models/movie_load_status.dart';
import '../widgets/movie_list_states.dart';
import '../widgets/tmdb_poster_image.dart';
import '../theme/app_colors.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/rating_dialog.dart';
import '../widgets/favorite_button.dart';
import '../view_models/favorite_detail_view_model.dart';

class MovieDetailPage extends StatelessWidget {
  const MovieDetailPage({super.key});

  @override
  Widget build(BuildContext context) => Consumer<MovieDetailViewModel>(
    builder: (context, vm, _) =>
        vm.status == MovieLoadStatus.success && vm.movie != null
        ? MovieDetailScreen(movie: vm.movie!, genres: vm.genres)
        : Scaffold(
            appBar: AppBar(leading: const BackButton()),
            body: vm.status == MovieLoadStatus.error
                ? MovieErrorView(message: vm.message, onRetry: vm.load)
                : const MovieLoadingView(),
          ),
  );
}

class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({
    required this.movie,
    this.genres = const [],
    super.key,
  });

  final TmdbMovieDto movie;
  final List<TmdbGenreDto> genres;

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  Future<void> _openRatingDialog() async {
    final auth = context.read<AuthViewModel>();
    final version = auth.sessionVersion;
    if (!auth.isCurrent(version)) return;
    final model = context.read<MovieDetailViewModel>();
    final bookmark = context.read<FavoriteDetailViewModel>();
    final useMovieRecord = bookmark.isFavorite == false;
    String? closedError;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        movieTitle: widget.movie.title,
        showAddToFavorite: useMovieRecord,
        onClosedError: (message) => closedError = message,
        onSubmit: (score, comment, addToFavorites) async {
          if (!auth.isCurrent(version)) return;
          final rating = await model.createRating(
            score: score,
            comment: comment,
            useMovieRecord: useMovieRecord,
            addToFavorites: addToFavorites,
          );
          auth.storeRating(version, rating, movie: widget.movie);
        },
      ),
    );
    if (!mounted ||
        !auth.isCurrent(version) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final message = saved == true ? '평점을 저장했습니다.' : closedError;
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    await bookmark.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final bookmarkBusy = context.select(
      (FavoriteDetailViewModel model) => model.isBusy,
    );
    final score = context.select<AuthViewModel, int?>((auth) {
      for (final entry in auth.ratings) {
        if (entry.rating.movieId == movie.id) return entry.rating.score;
      }
      return null;
    });
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('detailBackButton'),
          onPressed: context.pop,
          icon: const Icon(Icons.arrow_back),
        ),
        centerTitle: true,
        title: const Text(
          'Cinema Archive',
          style: TextStyle(color: AppColors.primary, fontSize: 20),
        ),
        actions: [
          IconButton(
            tooltip: '공유하기',
            onPressed: () {},
            icon: const Icon(Icons.share_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 0.67,
            child: Hero(
              tag: 'poster-${movie.id}',
              child: TmdbPosterImage(posterPath: movie.posterPath),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        movie.title,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const FavoriteButton(),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  [
                    if ((movie.releaseDate?.length ?? 0) >= 4)
                      movie.releaseDate!.substring(0, 4),
                    ...widget.genres
                        .where((genre) => movie.genreIds.contains(genre.id))
                        .map((genre) => genre.name),
                    if (movie.runtime != null) '${movie.runtime}분',
                  ].join(' · '),
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                _RatingSummary(movie: movie),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    ...widget.genres
                        .where((genre) => movie.genreIds.contains(genre.id))
                        .map((genre) => Chip(label: Text(genre.name))),
                  ],
                ),
                const Divider(height: 38),
                const Text(
                  '시놉시스',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                  movie.overview.trim().isEmpty
                      ? '줄거리 정보가 없어요.'
                      : movie.overview,
                  style: const TextStyle(fontSize: 15, height: 1.65),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('openRatingDialog'),
                onPressed: score != null
                    ? () => context.push('/my/ratings')
                    : bookmarkBusy
                    ? null
                    : _openRatingDialog,
                icon: const Icon(Icons.rate_review_outlined),
                label: Text(score == null ? '평점 남기기' : '내 평점 $score점'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.movie});

  final TmdbMovieDto movie;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        KeyedSubtree(
          key: const Key('averageRatingIndicator'),
          child: RatingBarIndicator(
            rating: movie.voteAverage / 2,
            itemCount: 5,
            itemSize: 18,
            itemBuilder: (_, _) =>
                const Icon(Icons.star_rounded, color: AppColors.primary),
            unratedColor: AppColors.outline,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '${movie.voteAverage.toStringAsFixed(1)} / 10 (${_formatCount(movie.voteCount)})',
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  String _formatCount(int count) {
    final value = count.toString();
    if (value.length <= 3) return value;
    return '${value.substring(0, value.length - 3)},${value.substring(value.length - 3)}';
  }
}

class MovieNotFoundScreen extends StatelessWidget {
  const MovieNotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: const Center(child: Text('영화를 찾을 수 없습니다.')),
    );
  }
}
