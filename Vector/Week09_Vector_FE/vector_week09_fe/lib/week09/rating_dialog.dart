import 'package:flutter/material.dart';

import '../widgets/movielog_button.dart';
import 'movie_record_api_service.dart';
import 'session.dart';

class RatingDialog extends StatefulWidget {
  final bool showAddToFavorite;
  final RatingDto? current;
  final Future<void> Function(int score, String? comment, bool addToFavorites)
  onSubmit;
  const RatingDialog({
    super.key,
    this.showAddToFavorite = false,
    this.current,
    required this.onSubmit,
  });
  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  late int score = widget.current?.score ?? 0;
  late final comment = TextEditingController(
    text: widget.current?.comment ?? '',
  );
  bool add = false, busy = false;
  String? error;
  Future<void> save() async {
    if (busy || score < 1) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onSubmit(
        score,
        comment.text,
        widget.showAddToFavorite && add,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      final failure = apiFailure(e);
      if (!mounted) return;
      if (const {
        'RATING409_1',
        'FAVORITE409_1',
        'FAVORIT409_1',
        'MEMBER404_1',
      }.contains(failure.code)) {
        Navigator.pop(context, failure);
      } else {
        setState(() => error = failure.message);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(widget.current == null ? '평점을 남겨주세요' : '평점 수정'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: '$i점',
                      onPressed: busy ? null : () => setState(() => score = i),
                      icon: Icon(
                        i <= score ? Icons.star : Icons.star_border,
                        size: 32,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('rating-comment'),
              controller: comment,
              enabled: !busy,
              maxLength: 500,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: '코멘트 (선택, 최대 500자)',
                hintText: '이 영화의 인상적인 장면은…',
              ),
            ),
            if (widget.showAddToFavorite)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('즐겨찾기에도 추가'),
                value: add,
                onChanged: busy ? null : (v) => setState(() => add = v!),
              ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        MovieLogButton(
          label: '확인',
          loading: busy,
          onPressed: score < 1 ? null : save,
        ),
      ],
    ),
  );
}
