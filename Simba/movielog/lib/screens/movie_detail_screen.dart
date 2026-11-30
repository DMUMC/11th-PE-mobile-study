import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:provider/provider.dart';

import '../utils/movie_format.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/movie_detail_view_model.dart';
import '../widgets/favorite_button.dart';
import '../widgets/rating_dialog.dart';
import '../widgets/tmdb_poster_image.dart';

/// 영화 상세. 영화 DTO와 평점 등록 상태는 [MovieDetailViewModel]이 가진다.
/// (MovieDetailLoader가 extra 또는 TMDB 재조회로 DTO를 준비한다)
class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  @override
  void initState() {
    super.initState();
    // build()가 아니라 처음 한 번만 서버의 즐겨찾기 여부를 조회한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel>().load();
    });
  }

  Future<void> _openRatingDialog() async {
    final viewModel = context.read<MovieDetailViewModel>();
    final favorite = context.read<FavoriteDetailViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    // (Challenge) 아직 즐겨찾기하지 않은 영화일 때만 "즐겨찾기에도 추가"를 보여준다.
    final canAddFavorite = favorite.hasLoadedStatus && !favorite.isFavorite;
    String? closeMessage;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // 저장 중 바깥 탭으로 닫히는 것도 막는다.
      builder: (_) => RatingDialog(
        showAddToFavorite: canAddFavorite,
        onSubmit: (score, comment, addToFavorites) async {
          if (canAddFavorite) {
            // 즐겨찾기하지 않은 영화: POST /v8/movie-records (한 트랜잭션)
            await viewModel.saveMovieRecord(
              score: score,
              comment: comment,
              addToFavorites: addToFavorites,
            );
          } else {
            // 이미 즐겨찾기한 영화: POST /v8/ratings로 평점만
            await viewModel.createRating(score: score, comment: comment);
          }
          if (viewModel.submitStatus == SubmitStatus.success) return;
          final message = viewModel.submitMessage ?? '저장에 실패했습니다.';
          if (viewModel.closeDialogOnError) {
            // 409·회원 없음: Dialog를 닫고 Snackbar로 안내
            closeMessage = message;
            throw const RatingDialogClose();
          }
          // 400·네트워크: Dialog를 열어 둔 채 입력을 유지하고 이유를 보여준다.
          throw SubmitFailure(message);
        },
      ),
    );

    if (!mounted) return;
    if (saved == true) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('평점을 저장했습니다.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (closeMessage != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(closeMessage!),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    // 북마크를 서버 값으로 다시 맞춘다. (영화 기록으로 즐겨찾기가 추가됐을 수 있다)
    if (saved == true || closeMessage != null) favorite.refreshFromServer();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MovieDetailViewModel>();
    final movie = viewModel.movie;

    final year = releaseYearOf(movie.releaseDate);
    final score = movie.voteAverage / 2;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [IconButton(icon: const Icon(Icons.share), onPressed: () {})],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 상단 포스터 배너
            TmdbPosterImage(
              posterPath: movie.posterPath,
              width: double.infinity,
              height: 380,
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 제목·정보 오른쪽에 즐겨찾기(북마크) 버튼
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              movie.title,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            // release_date가 없으면 출시 연도를 표시하지 않는다.
                            if (year != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                year,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const FavoriteButton(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 읽기 전용 평점 (TMDB 10점 만점 → 5점 만점)
                  Row(
                    children: [
                      RatingBarIndicator(
                        rating: score,
                        itemBuilder: (context, _) =>
                            const Icon(Icons.star, color: Colors.amber),
                        itemCount: 5,
                        itemSize: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        fivePointScoreOf(movie.voteAverage),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Divider(height: 32),
                  const Text(
                    '시놉시스',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (movie.overview.trim().isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          '줄거리 정보가 없어요.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    Text(movie.overview, style: const TextStyle(height: 1.6)),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
      // 하단 액션 버튼 바
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _openRatingDialog,
                      icon: const Icon(Icons.rate_review_outlined),
                      label: const Text('평점 남기기'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
