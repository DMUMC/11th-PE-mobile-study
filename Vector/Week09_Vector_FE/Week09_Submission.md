# Week09 Vector FE — 구현 및 제출 안내

## 저장 위치

`/Users/inseong/Desktop/book-api/Week09_Vector_FE`

- `vector_week09_fe/`: Flutter 프로젝트.
- `Week09_Screenshots/`: 실제 Flutter 렌더러에서 생성한 위젯 화면 PNG 16장.
- `Week09_Verification.json`: 테스트 31개의 결과.

기존 8주차 작업 폴더가 현재 위치에서 발견되지 않아 남아 있는 7주차 프로젝트의 UI·assets를 복사하고, 대화에 기록된 세션·프로필 기능을 다시 연결했습니다. 사용자의 다른 저장소나 브랜치를 전환하거나 수정하지 않았습니다.

## 필수 미션

### A. 내 즐겨찾기

- 마이페이지의 평점 행 바로 아래에 내 즐겨찾기 행 추가 → `/my/favorites`.
- 보호 Dio의 FavoriteApiService로 즐겨찾기 API 4개 연결. 요청에 memberId를 보내지 않습니다.
- movieId로 TMDB 상세 조회 후 기존 MovieCard로 표시.
- 목록, 빈 목록, 목록 조회 실패, 개별 영화 상세 조회 실패를 구분.
- 개별 실패는 다른 카드를 유지하며 해당 영화만 재시도 가능.
- 카드 → 상세 → 즐겨찾기 해제 → 뒤로가기 시 목록 재조회 후 제거 확인.

### B. 페이지네이션

- TmdbMovieService.fetchPage에 page, genreId 및 query 인자 추가. 기존 fetchMovies는 호환성 유지.
- PagedMoviesViewModel과 MoviePageFooter 추가, MovieListScreen에서 첫 페이지만 조회.
- 더 보기로 다음 페이지 추가. 중복 요청 차단, 요청 중 기존 카드 유지, 실패한 페이지 재요청, 마지막 페이지에서 더 보기 숨김.
- 페이지 간 같은 영화 ID 중복 제거.
- 장르 변경 시 목록과 페이지 초기화. generation으로 이전 장르 응답 무시.

### C. 영화 검색

- `/movies/search`와 독립적인 PagedMoviesViewModel 연결.
- 영화 목록 AppBar의 검색 아이콘으로 진입.
- 기본 모드는 검색 제출 시에만 요청. trim한 빈 검색어는 요청하지 않음.
- 검색 결과·결과 없음·오류를 구분하고 더 보기 및 상세 이동 지원.
- 새 검색 제출 시 기존 목록 초기화, 이전 검색 응답 무시.

### D. 세션 및 보안

- SecureTokenStorage, 공개/보호 Dio, JWT AuthInterceptor, 세션 복원 및 redirect 연결.
- 로그아웃·계정 전환 즉시 즐겨찾기 메모리 삭제. 이전 계정의 늦은 응답은 반영하지 않음.
- AUTH401_2/3/4는 요청 epoch를 비교하여 현재 세션을 한 번만 정리. 로그인 화면에서 만료 안내.
- 403·409·네트워크 실패는 자동 로그아웃하지 않음.
- 토큰 및 비밀번호를 화면·캡처에 표시하지 않음. SharedPreferences에는 저장을 선택한 이메일만 기록.

## 챌린지 미션

- 검색 화면의 자동 검색 스위치: 기본 꺼짐. 켜면 입력 중 이전 Timer를 취소하고 500ms 뒤 검색. 제출 검색도 유지. 입력이 바뀌는 즉시 generation을 갱신하여 debounce 대기 중 도착한 이전 응답도 차단. dispose에서 Timer 취소.
- 영화 목록의 무한 스크롤 스위치: 기본 꺼짐. 켜면 extentAfter < 240에서 다음 페이지 자동 조회. 요청 중복 차단 유지. 다음 페이지 오류는 자동 반복하지 않고 재시도 버튼 표시. ScrollController 리스너 해제 및 dispose.
- RatingDialog: 별점 1~5, 코멘트 최대 500자, 아직 즐겨찾기하지 않은 영화의 최초 평점에만 즐겨찾기 체크박스 표시. 기본 showAddToFavorite=false.
- 신규 미즐겨찾기 영화는 POST /v8/movie-records에 movieId·정수 score·선택 comment·필수 boolean addToFavorites를 전달. 이미 즐겨찾기한 영화는 POST /v8/ratings 사용. 평점 수정은 PATCH 유지.
- 서버 RatingDto로 평점 갱신. 성공 후 대화상자를 닫고 안내한 뒤 즐겨찾기 상태 재조회.
- COMMON400·네트워크 오류는 대화상자와 입력 유지. RATING409_1·FAVORITE409_1·FAVORIT409_1·MEMBER404_1은 대화상자를 닫고 SnackBar 안내.
- 저장 중 확인 버튼 로딩, 입력·취소 비활성화 및 PopScope로 닫기 차단.

## 검증

- Flutter analyze: No issues found.
- 상태·API 테스트 16개 + 위젯/동작 테스트 15개 = 31개 통과.
- 첫 페이지만 조회, 다음 페이지 실패 후 같은 페이지 재시도, 중복 호출 차단, 장르/검색 응답 역전, 빈 검색어, dispose 후 응답, 중복 영화 제거, 개별 즐겨찾기 조회 실패·재시도, 계정 분리, 상세 해제 후 목록 재조회, API 요청 경로/body, 세션 정리, debounce 및 타이머 취소를 확인.
- macOS headless Flutter 엔진과 test_api LiveTest로 실제 테스트를 실행하고 캡처 생성. VM 서비스 포트나 시뮬레이터가 필요하지 않습니다.

**검증 범위:** 캡처와 테스트는 결정적인 테스트 API/TMDB 데이터를 사용합니다. 실제 서버, 실제 계정, MySQL 및 외부 TMDB와의 실연동 완료를 의미하지 않습니다. PNG는 구현된 Flutter 위젯의 실제 렌더링이며 이미지로 UI를 별도 재현한 것이 아닙니다.

## 일반 실행

```zsh
cd ~/Desktop/book-api/Week09_Vector_FE/vector_week09_fe
flutter pub get
flutter run --dart-define=MEMBER_API_URL=http://localhost:3000 --dart-define=TMDB_READ_ACCESS_TOKEN=실제_TMDB_읽기토큰
```

MEMBER_API_URL에는 공통 호스트를 넣습니다. 기본 인증 경로 prefix는 `/v7`, 즐겨찾기·평점·통합저장은 `/v8`입니다. 실제 서버 경로에 맞게 AUTH_API_PREFIX와 MOVIELOG_API_PREFIX를 변경할 수 있습니다.

이 대화에서 만든 8주차 백엔드는 버전 prefix가 없는 API이므로 연결 시 다음 옵션을 사용합니다.

```text
--dart-define=AUTH_API_PREFIX= --dart-define=MOVIELOG_API_PREFIX=
```

단, 그 백엔드 복사본에는 프로필 PATCH me·createdAt·평점 comment가 없어 해당 기능에는 워크북의 v7/v8 서버 또는 해당 필드를 구현한 백엔드가 필요합니다. 프론트의 코멘트를 누락시켜 성공한 것처럼 처리하지 않습니다.

## 테스트·캡처 재생성

일반 Flutter 환경:

```zsh
./scripts/verify_and_capture.sh
```

macOS에서 VM 서비스 포트를 열지 않는 headless 검증:

```zsh
./scripts/headless_verify_and_capture.sh
```

필요하면 FLUTTER_BIN으로 Flutter 실행 파일 경로를 지정합니다. 이 스크립트는 실제 테스트 31개를 실행하고 PNG와 검증 JSON을 다시 생성합니다. 프로젝트 설정과 assets는 그대로 사용하고 API만 테스트 대역으로 주입합니다.

## 주요 코드

- lib/week09/app.dart: 라우팅·의존성 조립·프로필.
- lib/week09/session.dart: 세션, 저장소, 인터셉터.
- lib/week09/favorite_api_service.dart, favorites_view_model.dart, favorites_screen.dart.
- lib/week09/paged_movies_view_model.dart, movie_list_screen.dart, movie_page_footer.dart.
- lib/week09/movie_search_screen.dart.
- lib/week09/movie_detail_view_model.dart, movie_detail_screen.dart.
- lib/week09/movie_record_api_service.dart, rating_dialog.dart.
- lib/services/tmdb_movie_service.dart: TMDB 페이지·검색 요청.
- test/week09/: 상태·API·위젯 테스트와 테스트 데이터.

## 트러블슈팅

네트워크와 시뮬레이터 접근 제한으로 일반 Flutter test 실행 방식의 로컬 포트 생성이 어려웠습니다. 설치된 패키지 캐시를 사용하고, 포트가 필요 없는 headless Flutter 렌더링과 test_api 실행으로 실제 검증·캡처를 완료했습니다. 한글과 MaterialIcons 폰트를 로드하고 포스터 디코딩을 기다려 글자·아이콘·이미지가 빠지지 않도록 확인했습니다.
