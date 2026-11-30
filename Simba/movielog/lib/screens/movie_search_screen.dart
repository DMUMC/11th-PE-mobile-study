import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/tmdb_movie_dto.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/movie_page_footer.dart';
import '../widgets/movielog_button.dart';
import '../widgets/tmdb_poster_image.dart';

/// 영화 검색 (/movies/search). 영화 목록과 별도의 PagedMoviesViewModel을 쓴다.
/// - 제출(키보드 검색·검색 아이콘) 시 바로 검색한다.
/// - (Challenge) 입력이 500ms 멈추면 자동으로 검색한다. (debounce)
/// - 빈 검색어는 서버에 보내지 않는다.
class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key, required this.onOpenMovie});

  final Future<void> Function(TmdbMovieDto movie) onOpenMovie;

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  static const _debounceDuration = Duration(milliseconds: 500);

  final _text = TextEditingController();
  Timer? _debounce;
  String _submittedQuery = '';
  String? _inputError;

  void _submitSearch(String value) {
    _debounce?.cancel(); // 제출하면 대기 중인 자동 검색은 취소
    final query = value.trim();
    if (query.isEmpty) {
      setState(() => _inputError = '검색어를 입력해 주세요.');
      return;
    }
    if (query == _submittedQuery &&
        context.read<PagedMoviesViewModel>().phase != LoadPhase.error) {
      return; // 같은 검색어를 다시 요청하지 않는다.
    }
    setState(() {
      _inputError = null;
      _submittedQuery = query;
    });
    // 새 검색은 page 1부터. 이전 검색어의 늦은 응답은 generation으로 버려진다.
    context.read<PagedMoviesViewModel>().loadInitial(query: query);
  }

  /// (Challenge) 글자마다 요청하지 않고, 입력이 멈춘 뒤 마지막 값으로 한 번만 검색한다.
  void _onChanged(String value) {
    _debounce?.cancel();
    if (_inputError != null) setState(() => _inputError = null);
    _debounce = Timer(_debounceDuration, () {
      if (!mounted) return;
      if (value.trim().isEmpty) return; // 빈 검색어는 보내지 않는다.
      _submitSearch(value);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        centerTitle: true,
        title: const Text('영화 검색', style: AppTextStyles.appBarTitle),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      onSubmitted: _submitSearch,
                      decoration: InputDecoration(
                        hintText: '영화 제목을 입력하세요',
                        border: const OutlineInputBorder(),
                        errorText: _inputError,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '검색',
                    onPressed: () => _submitSearch(_text.text),
                    icon: const Icon(Icons.search),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Consumer<PagedMoviesViewModel>(
                builder: (context, vm, _) {
                  switch (vm.phase) {
                    case LoadPhase.idle:
                      // 처음 진입한 상태 (결과 없음과 구분)
                      return const _SearchMessage(
                        icon: Icons.search,
                        text: '검색어를 입력해 보세요.',
                      );
                    case LoadPhase.loading:
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppColors.violet,
                        ),
                      );
                    case LoadPhase.error:
                      return _SearchMessage(
                        icon: Icons.error_outline,
                        text: vm.errorMessage ?? '조회 오류입니다.',
                        action: MovieLogButton(
                          label: '다시 시도',
                          width: 96,
                          onPressed: vm.refresh,
                        ),
                      );
                    case LoadPhase.empty:
                      return _SearchMessage(
                        icon: Icons.movie_filter_outlined,
                        text: "'${vm.query}' 검색 결과가 없습니다.",
                      );
                    case LoadPhase.ready:
                      return ListView.builder(
                        itemCount: vm.movies.length + 1,
                        itemBuilder: (context, index) {
                          if (index == vm.movies.length) {
                            return MoviePageFooter(vm: vm);
                          }
                          final movie = vm.movies[index];
                          final year =
                              movie.releaseDate == null ||
                                  movie.releaseDate!.length < 4
                              ? null
                              : movie.releaseDate!.substring(0, 4);
                          return ListTile(
                            key: ValueKey(movie.id),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: TmdbPosterImage(
                                posterPath: movie.posterPath,
                                width: 40,
                                height: 60,
                              ),
                            ),
                            title: Text(
                              movie.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: year == null ? null : Text(year),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => widget.onOpenMovie(movie),
                          );
                        },
                      );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchMessage extends StatelessWidget {
  const _SearchMessage({required this.icon, required this.text, this.action});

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
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
