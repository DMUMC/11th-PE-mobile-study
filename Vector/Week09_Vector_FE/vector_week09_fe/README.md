# Week09 Vector FE

내 즐겨찾기, 페이지네이션, 검색, 세션 분리 및 챌린지(debounce·무한 스크롤·평점/즐겨찾기 통합 저장) 구현.

- 실행: `flutter run`에 MEMBER_API_URL, TMDB_READ_ACCESS_TOKEN 및 필요 시 API prefix 옵션 설정.
- 검증/캡처: `./scripts/verify_and_capture.sh`.
- macOS headless 검증/캡처: `./scripts/headless_verify_and_capture.sh`.
- 상세 설명: `../Week09_Submission.md`.
- 화면 PNG 16장: `../Week09_Screenshots/`.
- 검증 결과 JSON: `../Week09_Verification.json` (31개 통과).

현재 캡처는 테스트 API 응답을 주입한 실제 Flutter 위젯 렌더링입니다. 실서버·TMDB·DB 연동 검증과 구분합니다. 기존 7주차 파일은 호환성·참고를 위해 남겼으며 실제 실행 진입점은 lib/main.dart → Week09App입니다.
