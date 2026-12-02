# 9주차 프론트엔드

코드: project/ · 캡처: screenshots/ · 공통 로직 테스트 결과: verification.json

## 구현

로그인·보안 토큰 저장·세션 복원·내 정보 로딩/실패/재시도·닉네임 수정·로그아웃·평점 등록/수정/삭제를 재구성했습니다. 이메일 저장(이메일만), 가입일 표시, 수정 취소 확인창도 포함합니다.

내 즐겨찾기 /my/favorites, 목록/빈 목록/오류/개별 영화 조회 실패, 상세 해제 후 복귀 갱신을 구현했습니다. 영화 목록은 첫 페이지만 조회하고 더 보기·같은 페이지 재시도·중복 차단·장르 변경 시 응답 무효화를 적용했습니다. /movies/search는 별도 상태를 사용하며 기본 제출 검색과 선택한 500ms debounce 검색을 지원합니다. 선택 가능한 무한 스크롤과 평점·코멘트·즐겨찾기 통합 저장 대화상자도 포함합니다.

## 실행

```zsh
cd project
flutter pub get
flutter run --dart-define=MEMBER_API_URL=http://localhost:3000 --dart-define=TMDB_READ_ACCESS_TOKEN=실제_읽기토큰
```

인증 기본 prefix는 /v7입니다. 평점 prefix는 8주차 /v7, 9주차 /v8입니다. 재구성한 BE는 두 prefix와 prefix 없는 경로를 모두 지원합니다. 실제 서버가 다르면 AUTH_API_PREFIX와 MOVIELOG_API_PREFIX를 설정하세요. 토큰이나 비밀번호를 소스에 넣지 않습니다.

## 검증·캡처 재생성 (macOS)

```zsh
cd project
./scripts/regenerate.sh
```

필요 시 FLUTTER_BIN으로 Flutter 실행 파일을 지정합니다. 실제 Flutter headless 엔진에서 공통 테스트 22개와 8·9주차 UI 시나리오를 실행합니다. 형제 폴더 구조를 유지하면 두 FE의 캡처를 함께 다시 생성합니다. VM 서비스 포트나 시뮬레이터가 필요하지 않습니다. API와 TMDB는 테스트 대역이므로 실연동 검증과 구분합니다.

## 주요 코드

- lib/main.dart: 해당 주차 진입점
- lib/workbook/core.dart: 인증, 보안 저장소, API 서비스, 페이지·즐겨찾기 상태
- lib/workbook/app.dart: 라우트·화면·대화상자 및 챌린지 UI
- test/workbook/core_test.dart: 상태·API 계약 테스트 22개
- tool/rebuild_evidence.dart: 실제 테스트 실행 및 Flutter UI 캡처

UI와 세션 코어를 공통으로 재작성한 버전입니다. 8주차 화면에서는 9주차의 즐겨찾기·검색·무한스크롤 진입을 숨깁니다.
