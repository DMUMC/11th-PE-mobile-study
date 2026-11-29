import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/movie_poster.dart';
import 'movie_detail_view_model.dart';
import 'rating_dialog.dart';
import 'session.dart';

class Week09MovieDetailScreen extends StatefulWidget {
  final MovieDetailViewModel model;
  const Week09MovieDetailScreen({super.key, required this.model});
  @override
  State<Week09MovieDetailScreen> createState() =>
      _Week09MovieDetailScreenState();
}

class _Week09MovieDetailScreenState extends State<Week09MovieDetailScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.model.load());
  }

  @override
  void dispose() {
    widget.model.dispose();
    super.dispose();
  }

  void notice(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
  Future<void> rate() async {
    final model = widget.model;
    final e = model.auth.epoch;
    final result = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RatingDialog(
        showAddToFavorite: !model.favorite && model.rating == null,
        current: model.rating,
        onSubmit: model.saveRating,
      ),
    );
    if (!mounted || e != model.auth.epoch) return;
    if (result is ApiFailure) {
      notice(result.message);
    }
    if (result == true) {
      notice('평점을 저장했습니다.');
      await model.refreshFavorite();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final model = widget.model, movie = model.movie;
      return Scaffold(
        appBar: AppBar(title: const Text('영화 상세')),
        body: model.loading
            ? const Center(child: CircularProgressIndicator())
            : model.error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(model.error!),
                    TextButton(
                      onPressed: model.load,
                      child: const Text('다시 시도'),
                    ),
                  ],
                ),
              )
            : movie == null
            ? const SizedBox()
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  SizedBox(
                    height: 320,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: MoviePoster(source: movie.image),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    movie.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(movie.metadata),
                  const SizedBox(height: 16),
                  Text(movie.synopsis),
                  const SizedBox(height: 24),
                  if (model.rating != null)
                    Text('내 평점: ${model.rating!.score} / 5'),
                  if (model.favoriteError != null)
                    Column(
                      children: [
                        Text(model.favoriteError!),
                        TextButton(
                          onPressed: model.refreshFavorite,
                          child: const Text('즐겨찾기 상태 다시 시도'),
                        ),
                      ],
                    ),
                  OutlinedButton.icon(
                    onPressed: model.toggling || model.favoriteError != null
                        ? null
                        : () async {
                            try {
                              await model.toggleFavorite();
                            } catch (e) {
                              if (mounted) notice(apiFailure(e).message);
                            }
                          },
                    icon: Icon(
                      model.favorite ? Icons.bookmark : Icons.bookmark_border,
                    ),
                    label: Text(
                      model.toggling
                          ? '처리 중…'
                          : model.favorite
                          ? '즐겨찾기 해제'
                          : '즐겨찾기 추가',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: model.favoriteError != null || model.toggling
                        ? null
                        : rate,
                    child: Text(model.rating == null ? '평점 남기기' : '평점 수정'),
                  ),
                ],
              ),
      );
    },
  );
}
