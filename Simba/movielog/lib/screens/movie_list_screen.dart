import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_genre_dto.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/tmdb_movie_service.dart';
import '../theme/app_colors.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/genre_filter_bottom_sheet.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_page_footer.dart';

/// 영화 탭. 9주차: Discover 최대 30개 수집 대신 첫 page + "더 보기"로 한 page씩 불러온다.
/// 장르 다중 선택(5주차 Challenge)은 그대로 유지하고, 선택이 바뀌면 첫 page부터 다시 불러온다.
class MovieListScreen extends StatefulWidget {
  const MovieListScreen({super.key});

  @override
  State<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends State<MovieListScreen> {
  List<TmdbGenreDto> _genres = const [];
  Map<int, String> _genreNames = const {};

  @override
  void initState() {
    super.initState();
    _loadGenres();
  }

  /// 장르는 카드 라벨·필터용 공개 정보다. 실패해도 영화 목록은 그대로 보여준다.
  Future<void> _loadGenres() async {
    try {
      final genres = await context.read<TmdbMovieService>().fetchGenres();
      if (!mounted) return;
      setState(() {
        _genres = genres;
        _genreNames = {for (final genre in genres) genre.id: genre.name};
      });
    } catch (_) {}
  }

  String? _genreNameOf(TmdbMovieDto movie) {
    for (final id in movie.genreIds) {
      final name = _genreNames[id];
      if (name != null) return name;
    }
    return null;
  }

  Future<void> _openFilterBottomSheet(PagedMoviesViewModel vm) async {
    final result = await GenreFilterBottomSheet.show(
      context,
      genres: _genres,
      initialSelectedIds: vm.genreIds ?? const [],
    );
    // 바깥을 눌러 닫으면 null → 선택을 바꾸지 않는다. 빈 목록이면 전체로 요청한다.
    if (result != null) vm.loadInitial(genreIds: result);
  }

  void _toggleGenre(PagedMoviesViewModel vm, int genreId) {
    final next = [...?vm.genreIds];
    if (!next.remove(genreId)) next.add(genreId);
    vm.loadInitial(genreIds: next); // generation이 올라가 이전 장르 응답은 버려진다.
  }

  void _openDetail(TmdbMovieDto movie) {
    // 배열 index가 아니라 TMDB id를 경로로 전달한다.
    context.push('/movies/${movie.id}', extra: movie);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PagedMoviesViewModel>(
      builder: (context, vm, child) {
        final selectedCount = vm.genreIds?.length ?? 0;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '영화',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              IconButton(
                tooltip: '영화 검색',
                icon: const Icon(Icons.search),
                onPressed: () => context.push('/movies/search'),
              ),
              IconButton(
                tooltip: '장르 필터',
                onPressed: _genres.isEmpty
                    ? null
                    : () => _openFilterBottomSheet(vm),
                icon: Badge(
                  isLabelVisible: selectedCount > 0,
                  backgroundColor: AppColors.violet,
                  label: Text('$selectedCount'),
                  child: const Icon(Icons.filter_list),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              _GenreChipBar(
                genres: _genres,
                selectedIds: vm.genreIds,
                onAll: () => vm.loadInitial(),
                onToggle: (id) => _toggleGenre(vm, id),
              ),
              Expanded(child: _buildContent(vm)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContent(PagedMoviesViewModel vm) {
    switch (vm.phase) {
      case LoadPhase.idle || LoadPhase.loading:
        return const _MovieListLoading();
      case LoadPhase.empty:
        return _MovieListMessage(
          icon: Icons.movie_filter_outlined,
          message: '조건에 맞는 영화가 없어요.\n다른 장르를 선택해 보세요.',
          onRefresh: vm.refresh,
        );
      case LoadPhase.error:
        return _MovieListMessage(
          icon: Icons.wifi_off_rounded,
          message: vm.errorMessage ?? '영화를 불러오지 못했어요.',
          actionLabel: '다시 시도',
          onAction: vm.refresh,
          onRefresh: vm.refresh,
        );
      case LoadPhase.ready:
        return RefreshIndicator(
          color: AppColors.violet,
          onRefresh: vm.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                sliver: SliverGrid.builder(
                  itemCount: vm.movies.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 20,
                    childAspectRatio: 0.65,
                  ),
                  itemBuilder: (context, index) {
                    final movie = vm.movies[index];
                    return MovieCard(
                      key: ValueKey(movie.id),
                      movie: movie,
                      genreLabel: _genreNameOf(movie),
                      onTap: () => _openDetail(movie),
                    );
                  },
                ),
              ),
              // 더 보기 / 추가 로딩 / 같은 page 다시 시도 / 끝
              SliverToBoxAdapter(child: MoviePageFooter(vm: vm)),
            ],
          ),
        );
    }
  }
}

/// "전체" + TMDB 장르 Chip. 여러 장르를 켜고 끌 수 있다.
class _GenreChipBar extends StatelessWidget {
  const _GenreChipBar({
    required this.genres,
    required this.selectedIds,
    required this.onAll,
    required this.onToggle,
  });

  final List<TmdbGenreDto> genres;
  final List<int>? selectedIds;
  final VoidCallback onAll;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    if (genres.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _GenreChip(label: '전체', selected: selectedIds == null, onTap: onAll),
          for (final genre in genres)
            _GenreChip(
              label: genre.name,
              selected: selectedIds?.contains(genre.id) ?? false,
              onTap: () => onToggle(genre.id),
            ),
        ],
      ),
    );
  }
}

class _GenreChip extends StatelessWidget {
  const _GenreChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.violet,
        backgroundColor: AppColors.warmWhite,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.white : AppColors.black,
        ),
        side: BorderSide(
          color: selected ? AppColors.violet : AppColors.chipBorder,
        ),
        shape: const StadiumBorder(),
      ),
    );
  }
}

/// 첫 로딩: 카드 모양의 회색 skeleton
class _MovieListLoading extends StatelessWidget {
  const _MovieListLoading();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: 6,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 20,
        childAspectRatio: 0.65,
      ),
      itemBuilder: (context, index) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(width: 100, height: 12, color: Colors.grey.shade200),
            const SizedBox(height: 6),
            Container(width: 60, height: 10, color: Colors.grey.shade200),
          ],
        );
      },
    );
  }
}

/// Empty / Error 상태. 당겨서 새로고침할 수 있다.
class _MovieListMessage extends StatelessWidget {
  const _MovieListMessage({
    required this.icon,
    required this.message,
    required this.onRefresh,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final Future<void> Function() onRefresh;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.violet,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 96),
        children: [
          Icon(icon, size: 48, color: AppColors.gray),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.gray, height: 1.5),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            Center(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.violet,
                ),
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
