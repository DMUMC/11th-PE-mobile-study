# MovieLog 9주차 프런트엔드 미션

## 구현 내용

### 필수 미션

- MovieLog 회원·평점 API를 `/v8`로 옮기고 즐겨찾기 등록, 목록, 영화별 상태, 해제를 연결했다.
- 영화 상세 제목 옆 북마크에 서버 상태를 표시한다. 등록·해제 중에는 북마크 위치에 로딩을 보여 주고 완료 후 Snackbar로 알린다.
- 마이페이지의 `내 즐겨찾기`는 MovieLog 목록을 먼저 조회하고, TMDB 상세를 `movieId` 기준으로 합친다. TMDB 상세가 실패한 영화에는 ID, 오류 안내, 해당 영화만 다시 불러오는 버튼을 표시한다. 상세에서 돌아오면 목록을 다시 조회한다.
- 영화 탭은 TMDB Discover 첫 페이지만 요청한다. 더 보기로 결과를 이어 붙이고, 다음 페이지 요청에 실패하면 이전 카드를 유지하며 같은 페이지를 다시 요청한다. 장르가 바뀌면 1페이지부터 다시 시작한다. 홈의 인기 영화는 최대 5개를 유지한다.
- 영화 탭 AppBar에서 검색 화면으로 이동한다. 공백 검색어는 요청하지 않는다. 결과·빈 결과·오류·다음 페이지를 구분하고, 결과 카드는 상세로 연결한다.
- MovieLog JWT는 지정된 HTTPS origin의 보호 경로에만 붙인다. 현재 토큰이 `AUTH401_2/3/4`로 거절되면 세션을 한 번만 정리한다.

### 선택 미션

- 검색어를 입력하고 500ms가 지나면 자동으로 검색한다. 검색 버튼이나 키보드 제출로 즉시 검색할 수도 있다.
- Discover 무한 스크롤은 `--dart-define=MOVIELOG_AUTO_PAGING=true`로 켤 수 있다. 기본 실행에서는 미션의 수동 더 보기를 재현할 수 있다.
- 상세 평점 Dialog에 `즐겨찾기에도 추가`를 넣었다. 아직 즐겨찾기하지 않은 영화는 `POST /v8/movie-records`로, 이미 즐겨찾기한 영화는 `POST /v8/ratings`로 저장한다. 네트워크·입력 오류에는 Dialog에서 입력을 유지하고, 중복·회원 없음 오류는 닫은 뒤 Snackbar에 표시한다.

## 구현 과정과 트러블슈팅

1. 즐겨찾기 응답에는 포스터와 제목이 없다. `movieId`별 TMDB 요청을 최대 4개씩 처리하고 응답 순서를 유지했다. 영화 하나의 보충 조회가 실패해도 나머지 즐겨찾기 카드는 그대로 표시된다.
2. 장르나 검색어를 바꿨을 때 이전 응답이 뒤늦게 도착할 수 있다. 첫 페이지를 새로 요청할 때 기존 요청을 취소하고, 응답을 반영하기 전에 요청 번호를 비교했다. 추가 페이지는 성공 후에만 다음 번호로 진행한다.
3. 409, 해제 시 즐겨찾기 404, 전송 타임아웃에서는 요청이 이미 처리됐을 수 있다. 자동으로 쓰기를 반복하지 않고 영화별 상태 GET으로 화면을 맞춘다. 확인도 실패하면 이전 아이콘을 유지하고 다음 탭에서 상태를 다시 확인한다.
4. 세션이 바뀌면 즐겨찾기 목록과 상세의 요청을 취소하고 화면 데이터를 지운다. 다음 세션에서 늦게 도착한 이전 401이나 성공 응답은 반영하지 않는다.

## 학습 문법

| 문법 | 정리 |
| --- | --- |
| Map | 영화 ID를 키로 써서 중복 결과를 제거하거나 같은 TMDB 상세 요청을 공유한다. |
| Future.wait | 진행 중인 여러 비동기 작업이 끝날 때까지 기다린다. |
| record | 즐겨찾기와 선택적으로 보충된 영화 데이터를 이름 있는 필드 두 개로 묶는다. |
| interface | 호출이 의존하는 메서드의 형태를 정의해 구현을 교체할 수 있다. |
| mixin | 상속 계층을 추가하지 않고 여러 클래스에 동일한 동작을 적용한다. |
| ValueKey | 영화 ID와 세션 버전이 바뀌면 Flutter가 상세 Provider의 상태를 새로 만든다. |
| 요청 generation | 응답이 최신 요청인지 비교해 이전 장르나 검색 결과가 끼어드는 일을 막는다. |

## 검증과 재현

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub --dart-define=WEEK09_CAPTURE=true test/week09_mission_test.dart
flutter run --dart-define=MOVIELOG_AUTO_PAGING=true
```

- Flutter 정적 분석에서 문제 없음. 기본 테스트 45개 통과, 별도 옵션으로 켜는 기존 실서비스 테스트 1개는 기본 실행에서 제외되었다.
- [공개 MovieLog v8 명세](https://workbook.devnoco.com/docs/v8-json)
- [TMDB 영화 검색 API](https://developer.themoviedb.org/reference/search-movie)
- [실제 API 응답 요약](evidence/week09/live-http.json). 공개 v8 즐겨찾기의 토큰 누락 401, TMDB Popular·Discover·Search 응답을 확인했다. 요청 헤더나 계정 정보는 기록하지 않았다.
- 위젯 테스트는 임시 응답을 주입해 성공·실패·지연 순서를 제어한다. 화면과 MP4는 이 환경에서 캡처한 결과를 사용했다.
- 공개 MovieLog에서 인증이 필요한 쓰기는 실행하지 않았다. 즐겨찾기와 영화 기록 쓰기 흐름은 위젯 테스트에서 요청 경로·본문·응답을 확인했다.

## 실행 화면 및 재생 영상

| 검증 | 증빙 |
| --- | --- |
| 영화 상세에서 북마크 등록·해제 및 Snackbar | [등록 화면](evidence/week09/favorite-added.png) · [재생 영상](evidence/week09/favorite-replay.mp4) |
| 마이페이지 → 내 즐겨찾기 → 상세 해제 → 복귀 갱신 | [목록](evidence/week09/favorites-restored-item.png) · [복귀 결과](evidence/week09/favorites-after-back.png) · [재생 영상](evidence/week09/favorites-back-replay.mp4) |
| 빈 목록·전체 오류·영화 한 건 조회 실패 | [빈 목록](evidence/week09/favorites-account-b.png) · [오류](evidence/week09/favorites-error.png) · [부분 실패](evidence/week09/favorites-partial.png) |
| 더 보기 → 다음 페이지 실패 → 같은 페이지 재시도 | [더 보기](evidence/week09/paging-more.png) · [재시도](evidence/week09/paging-retry.png) · [이어 붙인 목록](evidence/week09/paging-appended.png) · [재생 영상](evidence/week09/paging-replay.mp4) |
| 영화 검색과 상세 이동 | [검색 결과](evidence/week09/search-results.png) · [결과 없음](evidence/week09/search-empty.png) · [오류](evidence/week09/search-error.png) · [재생 영상](evidence/week09/search-replay.mp4) |
| 계정 전환 전후 즐겨찾기 격리 | [회원 A](evidence/week09/favorites-account-a.png) · [회원 B](evidence/week09/favorites-account-b.png) |
| 평점과 즐겨찾기 통합 저장 | [오류 시 입력 유지](evidence/week09/record-retry.png) · [저장 성공](evidence/week09/record-saved.png) · [재생 영상](evidence/week09/record-replay.mp4) |
| 토큰과 개인정보를 제외한 실제 HTTP 결과 | [응답 요약 화면](evidence/week09/live-http.png) |

장르·검색어 변경 후 늦은 응답 무시, `AUTH401_4` 세션 정리, `403` 세션 유지, `FAVORITE409_1` 및 `FAVORITE404_1` 뒤 GET 재조회는 [9주차 테스트](../test/week09_mission_test.dart)에서 순서와 결과를 확인했다.
