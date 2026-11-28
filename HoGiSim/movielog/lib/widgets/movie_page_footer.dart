import 'package:flutter/material.dart';

import '../view_models/paged_movies_view_model.dart';

class MoviePageFooter extends StatelessWidget {
  const MoviePageFooter({
    required this.model,
    this.automatic = false,
    super.key,
  });

  final PagedMoviesViewModel model;
  final bool automatic;

  @override
  Widget build(BuildContext context) {
    if (!model.hasMore) return const SizedBox.shrink();
    if (automatic && !model.isLoadingMore && model.pageError == null) {
      return const SizedBox(height: 24);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      child: Column(
        children: [
          if (model.pageError case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(error, textAlign: TextAlign.center),
            ),
          OutlinedButton(
            key: const Key('loadMoreMovies'),
            onPressed: model.isLoadingMore ? null : model.loadNextPage,
            child: model.isLoadingMore
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      semanticsLabel: '다음 페이지 불러오는 중',
                    ),
                  )
                : Text(model.pageError == null ? '더 보기' : '다시 시도'),
          ),
        ],
      ),
    );
  }
}
