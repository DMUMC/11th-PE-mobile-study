import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/favorite_models.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/movielog_button.dart';
import '../widgets/tmdb_poster_image.dart';

/// 마이페이지 → 내 즐겨찾기. root Navigator 위에 열려 하단 탭이 없다.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.onOpenMovie});

  /// 상세로 이동했다가 돌아오면 완료되는 Future
  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoritesViewModel>().refresh();
    });
  }

  Future<void> _open(FavoritesViewModel vm, TmdbMovieDto movie) async {
    await widget.onOpenMovie(movie);
    if (!mounted) return;
    // 상세에서 해제했을 수 있으므로 돌아오면 다시 조회한다.
    await vm.refresh(showLoading: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        centerTitle: true,
        title: const Text('내 즐겨찾기', style: AppTextStyles.appBarTitle),
      ),
      body: SafeArea(
        child: Consumer<FavoritesViewModel>(
          builder: (context, vm, _) {
            switch (vm.phase) {
              case LoadPhase.idle || LoadPhase.loading:
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.violet),
                );
              case LoadPhase.empty:
                return const _Message(
                  icon: Icons.bookmark_border,
                  text: '아직 즐겨찾기한 영화가 없습니다.\n영화 상세에서 북마크를 눌러 보세요.',
                );
              case LoadPhase.error:
                return _Message(
                  icon: Icons.error_outline,
                  text: vm.errorMessage ?? '조회 오류입니다.',
                  action: MovieLogButton(
                    label: '다시 시도',
                    width: 96,
                    onPressed: vm.refresh,
                  ),
                );
              case LoadPhase.ready:
                return RefreshIndicator(
                  color: AppColors.violet,
                  onRefresh: () => vm.refresh(showLoading: false),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    itemCount: vm.items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = vm.items[index];
                      return _FavoriteCard(
                        key: ValueKey(item.favorite.favoriteId),
                        item: item,
                        retrying: vm.retryingMovieIds.contains(
                          item.favorite.movieId,
                        ),
                        onRetry: () => vm.retryMovie(item.favorite.movieId),
                        onOpen: item.movie == null
                            ? null
                            : () => _open(vm, item.movie!),
                      );
                    },
                  ),
                );
            }
          },
        ),
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    super.key,
    required this.item,
    required this.retrying,
    required this.onRetry,
    required this.onOpen,
  });

  final FavoriteListItem item;
  final bool retrying;
  final VoidCallback onRetry;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final movie = item.movie;
    final date = item.favorite.createdAt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');

    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                // movie가 null이면 placeholder
                child: TmdbPosterImage(
                  posterPath: movie?.posterPath,
                  width: 56,
                  height: 84,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie?.title ?? '영화 #${item.favorite.movieId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: movie == null ? AppColors.gray : AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      movie == null
                          ? (item.errorMessage ?? '정보가 없습니다.')
                          : '${date.year}.${two(date.month)}.${two(date.day)} 즐겨찾기',
                      style: AppTextStyles.labelSmall,
                    ),
                  ],
                ),
              ),
              if (movie == null)
                // 영화 정보 한 건 실패: 이 카드만 다시 조회
                MovieLogButton(
                  label: '정보 재조회',
                  isLoading: retrying,
                  onPressed: onRetry,
                )
              else
                const Icon(Icons.chevron_right, color: AppColors.gray),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.gray),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.5),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
