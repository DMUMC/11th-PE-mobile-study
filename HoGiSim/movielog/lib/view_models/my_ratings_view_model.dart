import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../data/models/rating_with_movie.dart';
import '../data/services/rating_api_service.dart';
import 'auth_view_model.dart';

class MyRatingsViewModel extends ChangeNotifier {
  MyRatingsViewModel(this._service, this._auth)
    : _version = _auth.sessionVersion {
    _auth.addListener(_onRatingsChanged);
  }

  final RatingApiService _service;
  final AuthViewModel _auth;
  final int _version;
  final _selected = <int>{};
  bool _disposed = false;

  bool isWriting = false;
  bool isSelecting = false;
  bool isDeletingSelected = false;
  List<RatingWithMovie> get ratings => _active ? _auth.ratings : const [];
  int get selectedCount => _selected.length;
  bool isSelected(int ratingId) => _selected.contains(ratingId);
  bool get _active => !_disposed && _auth.isCurrent(_version);

  void _onRatingsChanged() {
    if (_disposed) return;
    _selected.retainAll(ratings.map((entry) => entry.rating.ratingId));
    if (ratings.isEmpty) isSelecting = false;
    notifyListeners();
  }

  void toggleSelectionMode() {
    if (!_active || isWriting || ratings.isEmpty) return;
    isSelecting = !isSelecting;
    _selected.clear();
    notifyListeners();
  }

  void toggleSelection(int ratingId) {
    if (isWriting || !isSelecting || !_owns(ratingId)) return;
    if (!_selected.remove(ratingId)) _selected.add(ratingId);
    notifyListeners();
  }

  bool _owns(int ratingId) =>
      ratings.any((entry) => entry.rating.ratingId == ratingId);

  Future<void> updateRating({
    required int ratingId,
    required int score,
    String? comment,
  }) => _writeRating(ratingId, () async {
    final updated = await _service.updateRating(
      ratingId: ratingId,
      score: score,
      comment: comment,
    );
    _auth.storeRating(_version, updated);
  });

  Future<void> deleteRating(int ratingId) => _writeRating(ratingId, () async {
    await _service.deleteRating(ratingId);
    _auth.removeRating(_version, ratingId);
  });

  Future<void> _writeRating(int id, Future<void> Function() write) async {
    if (!_active || isWriting || !_owns(id)) {
      throw StateError('이 평점을 수정하거나 삭제할 수 없습니다.');
    }
    isWriting = true;
    notifyListeners();
    try {
      await write();
    } catch (error) {
      if (apiErrorCode(error) == 'RATING404_1') {
        _auth.removeRating(_version, id);
      }
      rethrow;
    } finally {
      isWriting = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<int> deleteSelectedRatings() async {
    if (!_active || isWriting || !isSelecting || _selected.isEmpty) return 0;

    final ids = _selected.toList();
    var failed = 0;
    isWriting = true;
    isDeletingSelected = true;
    notifyListeners();
    try {
      for (final id in ids) {
        if (!_active) break;
        try {
          await _service.deleteRating(id);
          _auth.removeRating(_version, id);
        } catch (error) {
          failed++;
          if (apiErrorCode(error) == 'RATING404_1') {
            _auth.removeRating(_version, id);
          }
        }
      }
      if (_selected.isEmpty) isSelecting = false;
    } finally {
      isDeletingSelected = false;
      isWriting = false;
      if (!_disposed) notifyListeners();
    }
    return failed;
  }

  @override
  void dispose() {
    _disposed = true;
    _auth.removeListener(_onRatingsChanged);
    super.dispose();
  }
}
