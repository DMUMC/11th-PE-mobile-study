import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/network/api_error.dart';
import '../data/models/favorite_models.dart';
import '../data/models/rating_request.dart';
import '../data/models/tmdb_movie_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/rating_api_service.dart';
import 'auth_view_model.dart';
import 'session_ratings_store.dart';
import 'submit_status.dart';

export 'submit_status.dart';

/// 영화 상세 화면 ViewModel. 이 화면에서는 평점 "등록"만 한다.
/// v8: memberId 없이 Authorization 헤더(토큰)로 누구의 요청인지 서버가 판단한다.
class MovieDetailViewModel extends ChangeNotifier {
  MovieDetailViewModel(
    this._ratingService,
    this._auth,
    this._store,
    this.movie, {
    this.favoriteApi,
  });

  final RatingApiService _ratingService;
  final AuthViewModel _auth;
  final SessionRatingsStore _store;

  /// (Challenge) 영화 기록 저장용. null이면 평점만 등록한다.
  final FavoriteApiService? favoriteApi;
  final TmdbMovieDto movie;

  SubmitStatus submitStatus = SubmitStatus.idle;
  String? submitMessage;

  /// true면 Dialog를 닫고 Snackbar로 안내한다. (409·회원 없음처럼 다시 눌러도 해결되지 않는 오류)
  /// false면 Dialog를 열어 둔 채 입력을 유지한다. (400·네트워크 실패)
  bool closeDialogOnError = false;

  bool _disposed = false;

  static const _closeDialogCodes = {
    'RATING409_1',
    'FAVORITE409_1',
    'MEMBER404_1',
  };

  /// 평점만 등록 (POST /v8/ratings)
  Future<void> createRating({required int score, String? comment}) {
    return _submit(() async {
      final created = await _ratingService.createRating(
        // body에 memberId는 없다. movieId는 TMDB 영화 id 그대로.
        CreateRatingRequest(movieId: movie.id, score: score, comment: comment),
      );
      return created;
    });
  }

  /// (Challenge) 평점 + 즐겨찾기를 한 번에 저장 (POST /v8/movie-records).
  /// 서버가 한 트랜잭션으로 처리하므로 하나라도 실패하면 둘 다 저장되지 않는다.
  Future<void> saveMovieRecord({
    required int score,
    String? comment,
    required bool addToFavorites,
  }) {
    final api = favoriteApi;
    if (api == null) return createRating(score: score, comment: comment);
    return _submit(() async {
      final record = await api.createMovieRecord(
        CreateMovieRecordRequest(
          movieId: movie.id,
          score: score,
          comment: comment,
          addToFavorites: addToFavorites,
        ),
      );
      return record.rating;
    });
  }

  Future<void> _submit(Future<dynamic> Function() request) async {
    if (submitStatus == SubmitStatus.submitting) return;
    final version = _auth.sessionVersion;
    submitStatus = SubmitStatus.submitting;
    submitMessage = null;
    closeDialogOnError = false;
    _notify();

    // 로그아웃·계정 전환 뒤 늦게 도착한 응답은 반영하지 않는다.
    bool isStale() => _disposed || version != _auth.sessionVersion;

    try {
      final rating = await request();
      if (isStale()) return;
      _store.upsert(rating); // 응답의 Rating 객체로 내 평점 목록을 갱신
      submitStatus = SubmitStatus.success;
    } on DioException catch (error) {
      if (isStale()) return;
      submitStatus = SubmitStatus.error;
      final code = apiErrorCode(error);
      if (isSessionExpiredCode(code)) {
        submitMessage = '로그인이 만료됐어요.';
        closeDialogOnError = true;
        await _auth.expireSession(sessionVersion: version);
        return;
      }
      closeDialogOnError = _closeDialogCodes.contains(code);
      submitMessage = switch (code) {
        'RATING409_1' => '이미 이 영화에 평점을 남기셨어요. 마이페이지에서 기존 기록을 확인해 주세요.',
        'FAVORITE409_1' => '이미 즐겨찾기한 영화라 평점이 저장되지 않았어요.',
        'MEMBER404_1' => '회원 정보를 찾을 수 없어요.',
        _ => writeErrorMessage(error),
      };
    } catch (_) {
      if (isStale()) return;
      submitStatus = SubmitStatus.error;
      submitMessage = '평점 응답을 확인하지 못했어요.';
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
