import 'package:flutter/material.dart';

import '../core/network/api_error.dart';
import '../data/models/rating_request.dart';
import '../data/services/rating_api_service.dart';
import 'movie_rating_input.dart';
import 'movielog_button.dart';

class RatingDialog extends StatefulWidget {
  const RatingDialog({
    required this.onSubmit,
    this.movieTitle,
    this.initialScore = 0,
    this.initialComment,
    this.showAddToFavorite = false,
    this.onClosedError,
    super.key,
  });

  final String? movieTitle;
  final int initialScore;
  final String? initialComment;
  final bool showAddToFavorite;
  final ValueChanged<String>? onClosedError;
  final Future<void> Function(int score, String? comment, bool addToFavorites)
  onSubmit;

  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  late int _score = widget.initialScore;
  late final _commentController = TextEditingController(
    text: widget.initialComment,
  );
  bool _submitting = false;
  bool _addToFavorites = false;
  String? _errorText;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || _score == 0) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final comment = _commentController.text.trim();

    try {
      await widget.onSubmit(
        _score,
        comment.isEmpty ? null : comment,
        widget.showAddToFavorite && _addToFavorites,
      );
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted || isSessionError(error)) return;
      final message = writeRatingErrorMessage(error);
      if (widget.onClosedError case final close?) {
        if (const {
              'RATING409_1',
              'FAVORITE409_1',
              'MEMBER404_1',
            }.contains(apiErrorCode(error)) &&
            ModalRoute.of(context)?.isCurrent == true) {
          close(message);
          Navigator.pop(context, false);
          return;
        }
      }
      final useSnackBar = const {
        'RATING403_1',
        'RATING409_1',
      }.contains(apiErrorCode(error));
      setState(() {
        _submitting = false;
        _errorText = useSnackBar ? null : message;
      });
      if (useSnackBar) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_submitting,
    child: AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      scrollable: true,
      title: const Text('평점을 남겨주세요'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.movieTitle case final title?) ...[
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: MovieRatingInput(
              rating: _score.toDouble(),
              enabled: !_submitting,
              onChanged: (value) => setState(() {
                _score = validateServerScore(value);
                _errorText = null;
              }),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('ratingCommentField'),
            controller: _commentController,
            enabled: !_submitting,
            maxLength: 500,
            maxLines: 3,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
            decoration: const InputDecoration(hintText: '코멘트를 남겨보세요 (선택)'),
          ),
          if (widget.showAddToFavorite)
            CheckboxListTile(
              key: const Key('addToFavoritesCheckbox'),
              contentPadding: EdgeInsets.zero,
              title: const Text('즐겨찾기에도 추가'),
              value: _addToFavorites,
              onChanged: _submitting
                  ? null
                  : (value) => setState(() => _addToFavorites = value ?? false),
            ),
          if (_errorText case final message?)
            Text(
              message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('취소'),
        ),
        MovieLogButton(
          key: const Key('submitRatingButton'),
          label: '확인',
          isLoading: _submitting,
          onPressed: _score == 0 ? null : _submit,
        ),
      ],
    ),
  );
}
