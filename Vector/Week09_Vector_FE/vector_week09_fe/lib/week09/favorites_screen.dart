import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/movie_card.dart';
import 'favorites_view_model.dart';

class FavoritesScreen extends StatefulWidget {
  final FavoritesViewModel model;
  const FavoritesScreen({super.key, required this.model});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(widget.model.load);
  }

  Future<void> open(int id) async {
    await context.push('/movies/$id');
    if (mounted) await widget.model.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) {
      final model = widget.model;
      return Scaffold(
        appBar: AppBar(
          title: const Text('내 즐겨찾기'),
          actions: [
            IconButton(
              tooltip: '새로고침',
              onPressed: model.load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: model.loading
            ? const Center(child: CircularProgressIndicator())
            : model.error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('즐겨찾기를 불러오지 못했어요.'),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(model.error!, textAlign: TextAlign.center),
                    ),
                    FilledButton(
                      onPressed: model.load,
                      child: const Text('다시 시도'),
                    ),
                  ],
                ),
              )
            : model.items.isEmpty
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_border, size: 64),
                    SizedBox(height: 16),
                    Text('아직 즐겨찾기한 영화가 없어요.'),
                  ],
                ),
              )
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: model.items.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 20,
                  childAspectRatio: 0.53,
                ),
                itemBuilder: (context, index) {
                  final item = model.items[index];
                  if (item.movie != null) {
                    return MovieCard(
                      movie: item.movie!,
                      onTap: () => unawaited(open(item.movieId)),
                    );
                  }
                  return Card.outlined(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.broken_image_outlined, size: 44),
                          const SizedBox(height: 16),
                          Text('영화 #${item.movieId}'),
                          const Text(
                            '영화 정보를 불러오지 못했어요.',
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: model.retrying.contains(item.movieId)
                                ? null
                                : () => model.retryMovie(item.movieId),
                            child: Text(
                              model.retrying.contains(item.movieId)
                                  ? '불러오는 중…'
                                  : '이 영화 다시 시도',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      );
    },
  );
}
