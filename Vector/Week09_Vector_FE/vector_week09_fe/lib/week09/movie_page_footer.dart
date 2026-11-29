import 'package:flutter/material.dart';

import 'paged_movies_view_model.dart';

class MoviePageFooter extends StatelessWidget {
  final PagedMoviesViewModel model;
  final bool infiniteScroll;
  const MoviePageFooter({
    super.key,
    required this.model,
    this.infiniteScroll = false,
  });
  @override
  Widget build(BuildContext context) {
    if (!model.hasMore) {
      return model.items.isEmpty
          ? const SizedBox()
          : const Padding(
              padding: EdgeInsets.all(24),
              child: Text('마지막 영화까지 확인했어요.', textAlign: TextAlign.center),
            );
    }
    if (model.loadingNext) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: '다음 페이지 로딩'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (model.nextError != null)
            Text(model.nextError!, textAlign: TextAlign.center),
          if (!infiniteScroll || model.nextError != null)
            FilledButton(
              onPressed: model.loadNextPage,
              child: Text(model.nextError == null ? '더 보기' : '다음 페이지 다시 시도'),
            ),
        ],
      ),
    );
  }
}
