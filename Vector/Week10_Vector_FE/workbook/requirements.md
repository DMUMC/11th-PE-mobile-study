# 첨부 워크북 요구사항

사용자가 프론트엔드 10주차로 정정한 자료입니다. 아래 항목은 첨부 자료의 요구사항이며 완료 결과는 verification과 README를 참고합니다.

## 필수 A — 앱 정보·아이콘·네이티브 Splash
- 표시명 MovieLog, 버전 1.0.0+1, applicationId는 com.example로 시작하지 않음.
- Android namespace·MainActivity package·폴더 경로 일치, 기본 패키지 잔존 확인.
- main AndroidManifest.xml에 INTERNET 권한, release TMDB/MovieLog API 호출 확인.
- flutter_launcher_icons로 MovieLog 런처 아이콘 생성.
- flutter_native_splash로 assets/icon/app_icon.png와 #FAF9F5 배경 적용.
- Android 11 이하·iOS color/image, Android 12 이상 android_12 구분.
- 기기 OS 버전 기록, OS 네이티브 Splash와 8주차 세션 확인 화면 구분.

## 필수 B — 환경값·민감정보
- .env에 TMDB_ACCESS_TOKEN, Git 제외, pubspec asset 등록.
- release 앱 영화 조회 확인.
- 캡처·영상·PR에 토큰/JWT/비밀번호/keystore 경로/개인 이메일 노출 금지.

## 필수 C — TMDB 출처
- 마이페이지 정보 아이콘 → /my/about → 뒤로 마이페이지.
- MovieLog, package_info_plus로 읽은 버전, TMDB 로고 표시.
- 고지: This product uses the TMDB API but is not endorsed or certified by TMDB.
- 화면 글꼴 스타일은 AppTextStyles 사용.

## 필수 D — 서명·APK
- upload keystore와 android/key.properties 생성, 두 파일 Git 제외.
- flutter build apk --release 성공과 app-release.apk 확인.
- apksigner verify --verbose --print-certs 결과 SHA-256과 upload key 지문 비교.
- 인증서 이름만으로 debug/release 판단 금지.

## 필수 E — 설치·Smoke Test
- 릴리스 APK를 기기 또는 에뮬레이터에 설치.
- 로그인 → 홈 → 검색 → 상세 → 즐겨찾기 등록/해제 → 마이페이지 → 앱 정보 → 로그아웃 → 보호 화면 차단.
- 각 단계 성공/실패/미검증 기록, 미검증 사유 명시.

## 선택 A — iOS
- flutter doctor -v, Xcode Runner Display Name·Bundle ID 확인.
- flutter build ios --release --no-codesign 성공 화면. 서명 없는 결과는 기기 설치 불가.
- Simulator는 debug 실행으로 Smoke Test 기록.
- 빌드 성공/Xcode target/시뮬레이터 화면 제출. 실패 시 실제 로그·원인·미검증 범위 기록.

## 선택 B — 어댑티브 아이콘
- 투명 전경 이미지에서 로고를 중앙 약 66%로 배치.
- adaptive_icon_background·adaptive_icon_foreground 설정 후 아이콘 생성.
- 재설치하여 잘림과 여러 마스크 확인, 홈 화면 적용 전후 비교 제출.
