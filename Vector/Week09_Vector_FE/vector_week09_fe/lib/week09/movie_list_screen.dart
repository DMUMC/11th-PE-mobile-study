import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/movie_card.dart';
import 'movie_page_footer.dart';
import 'movie_page.dart';
import 'paged_movies_view_model.dart';

class MovieListScreen extends StatefulWidget {
  final PagedMovieService service;
  const MovieListScreen({super.key, required this.service});
  @override
  State<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends State<MovieListScreen> {
  late final model = PagedMoviesViewModel(widget.service);
  final scroll = ScrollController();
  bool infinite = false;
  @override
  void initState() {
    super.initState();
    scroll.addListener(_scrolled);
    unawaited(model.reset());
  }

  void _scrolled() {
    if (infinite &&
        scroll.hasClients &&
        scroll.position.extentAfter < 240 &&
        model.nextError == null) {
      unawaited(model.loadNextPage());
    }
  }

  @override
  void dispose() {
    scroll.removeListener(_scrolled);
    scroll.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('영화 목록'),
        actions: [
          IconButton(
            tooltip: '영화 검색',
            onPressed: () => context.push('/movies/search'),
            icon: const Icon(Icons.search),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final genre in const <int?, String>{
                  null: '전체',
                  18: '드라마',
                  10749: '로맨스',
                  28: '액션',
                  878: 'SF',
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(genre.value),
                      selected: model.genreId == genre.key,
                      onSelected: (_) {
                        if (scroll.hasClients) scroll.jumpTo(0);
                        unawaited(model.reset(genreId: genre.key));
                      },
                    ),
                  ),
              ],
            ),
          ),
          SwitchListTile(
            dense: true,
            title: const Text('무한 스크롤'),
            subtitle: const Text('끄면 더 보기 버튼으로 불러와요'),
            value: infinite,
            onChanged: (v) {
              setState(() => infinite = v);
              if (v) _scrolled();
            },
          ),
          Expanded(
            child: MoviePagesBody(
              model: model,
              scroll: scroll,
              infinite: infinite,
            ),
          ),
        ],
      ),
    ),
  );
}

class MoviePagesBody extends StatelessWidget {
  final PagedMoviesViewModel model;
  final ScrollController? scroll;
  final bool infinite;
  const MoviePagesBody({
    super.key,
    required this.model,
    this.scroll,
    this.infinite = false,
  });
  @override
  Widget build(BuildContext context) {
    if (model.loadingFirst) {
      return const Center(child: CircularProgressIndicator());
    }
    if (model.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(model.error!),
            TextButton(onPressed: model.retry, child: const Text('다시 시도')),
          ],
        ),
      );
    }
    if (!model.started) return const Center(child: Text('검색어를 입력하고 검색해주세요.'));
    if (model.items.isEmpty) return const Center(child: Text('검색 결과가 없습니다.'));
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate((context, index) {
              final movie = model.items[index];
              return MovieCard(
                movie: movie,
                onTap: () => context.push('/movies/${movie.id}'),
              );
            }, childCount: model.items.length),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 20,
              childAspectRatio: 0.53,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: MoviePageFooter(model: model, infiniteScroll: infinite),
        ),
      ],
    );
  }
}
