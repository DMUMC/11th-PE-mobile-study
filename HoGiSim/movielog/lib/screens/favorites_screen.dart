import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../view_models/favorites_view_model.dart';
import '../view_models/movie_load_status.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_list_states.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<FavoritesViewModel>();
    return Scaffold(
      appBar: AppBar(title: const Text('내 즐겨찾기')),
      body: switch (model.status) {
        MovieLoadStatus.idle ||
        MovieLoadStatus.loading => const MovieLoadingView(),
        MovieLoadStatus.empty => const Center(child: Text('등록한 즐겨찾기가 없습니다.')),
        MovieLoadStatus.error => MovieErrorView(
          message: model.message,
          onRetry: model.refresh,
        ),
        MovieLoadStatus.success => RefreshIndicator(
          onRefresh: model.refresh,
          child: LayoutBuilder(
            builder: (context, constraints) => GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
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
              itemCount: model.items.length,
              itemBuilder: (context, index) {
                final entry = model.items[index];
                final id = entry.favorite.movieId;
                Future<void> open() async {
                  await context.push('/movies/$id', extra: entry.movie);
                  if (context.mounted) await model.refresh();
                }

                final movie = entry.movie;
                return movie != null
                    ? MovieCard(movie: movie, onTap: open)
                    : Card(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.broken_image_outlined),
                                Text(
                                  '영화 ID $id\n영화 정보를 불러오지 못했습니다.',
                                  textAlign: TextAlign.center,
                                ),
                                if (model.isRetryingMovie(id))
                                  const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                else
                                  TextButton(
                                    onPressed: () => model.retryMovie(id),
                                    child: const Text('정보 재조회'),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
              },
            ),
          ),
        ),
      },
    );
  }
}
