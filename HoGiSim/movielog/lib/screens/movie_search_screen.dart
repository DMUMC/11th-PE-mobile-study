import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/services/tmdb_movie_service.dart';
import '../view_models/movie_load_status.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/movie_list_states.dart';
import '../widgets/movie_results_grid.dart';

class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key});

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  Timer? _debounce;
  String _query = '';
  String? _requested;

  void _changed(String text) {
    final query = text.trim();
    if (query == _query) return;
    _debounce?.cancel();
    _query = query;
    _requested = null;
    context.read<PagedMoviesViewModel>().clear();
    if (query.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _submit(query);
    });
  }

  void _submit(String text) {
    _debounce?.cancel();
    final query = text.trim();
    final model = context.read<PagedMoviesViewModel>();
    if (query.isEmpty) {
      _requested = null;
      model.clear();
      return;
    }
    if (_requested == query && model.status != MovieLoadStatus.error) return;
    _requested = query;
    final tmdb = context.read<TmdbMovieService>();
    unawaited(
      model.loadFirst(
        (page, token) =>
            tmdb.searchMovies(query, page: page, cancelToken: token),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<PagedMoviesViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('영화 검색')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: TextField(
              key: const Key('movieSearchField'),
              textInputAction: TextInputAction.search,
              onChanged: _changed,
              onSubmitted: _submit,
              decoration: InputDecoration(
                labelText: '영화 제목',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: '검색',
                  onPressed: () => _submit(_query),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
          ),
          Expanded(
            child: switch (model.status) {
              MovieLoadStatus.idle => const Center(
                child: Text('검색할 영화 제목을 입력해 주세요.'),
              ),
              MovieLoadStatus.loading => const MovieSkeletonGrid(count: 6),
              MovieLoadStatus.empty => const Center(
                child: Text('검색 결과가 없습니다.'),
              ),
              MovieLoadStatus.error => MovieErrorView(
                message: model.message,
                onRetry: model.retry,
              ),
              MovieLoadStatus.success => MovieResultsGrid(
                key: ValueKey(_requested),
                movies: model.movies,
                model: model,
              ),
            },
          ),
        ],
      ),
    );
  }
}
