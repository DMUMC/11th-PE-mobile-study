# 10주차 프론트엔드 — MovieLog 릴리스 준비

9주차 Vector 앱을 복사해 10주차 작업을 분리했습니다. 기존 프로젝트는 수정하지 않았습니다.

- `project/`: 앱 소스, Android/iOS 설정, 재실행 스크립트
- `workbook/requirements.md`: 첨부 워크북 요구사항 정리
- `screenshots/`: 실제 Flutter 엔진으로 렌더링한 UI 캡처. 테스트 API·버전 대역 사용
- `verification/`: 코드 분석, 테스트, 캡처 및 빌드 결과

## 적용 사항

MovieLog 표시명과 1.0.0+1 버전, `com.example`을 사용하지 않는 패키지 ID, main manifest의 INTERNET 권한, 기본/어댑티브 아이콘, #FAF9F5 네이티브 Splash를 설정했습니다. 마이페이지 정보 아이콘에서 `/my/about`으로 이동하고 뒤로 돌아옵니다. 앱 정보는 package_info_plus 버전과 공식 TMDB 로고·고지문, AppTextStyles를 사용합니다.

실행 진입점에서 `.env`의 `TMDB_ACCESS_TOKEN`을 읽습니다. 현재 값은 비어 있습니다. `.env.example`을 참고해 실제 값을 로컬에서 입력해야 합니다. 토큰을 채워도 APK asset에서 추출될 수 있으므로 서버 비밀키를 넣지 않습니다.

## 실행

```sh
cd project
flutter pub get
flutter run --dart-define=MEMBER_API_URL=https://실제서버주소
```

기본 서버는 localhost:3000이며 Android 에뮬레이터에서는 호스트 접근 주소를 별도로 지정해야 합니다. 인증 /v7, 평점 /v8 규약은 9주차 앱을 따릅니다.

## 검증 범위와 남은 작업

Android SDK가 없어 릴리스 APK 빌드에 실패했습니다. APK 설치, 인증서 SHA-256 비교, 기기의 런처 아이콘·OS Splash, 실제 서버 로그인부터 로그아웃·보호 화면 차단까지의 연속 Smoke Test는 **미검증**입니다. 캡처는 테스트 API를 사용한 UI 확인용이며 릴리스 앱 설치 증거가 아닙니다. 버전 캡처도 플러그인 테스트 대역입니다.

업로드 키와 서명 속성은 로컬에 생성하고 Git 제외 규칙을 추가했습니다. 키·서명 속성·환경파일을 제출하거나 공개하지 마세요. 서명 인증서 지문 비교는 APK가 생성된 이후에 가능합니다.

Android SDK 설치 후 `flutter build apk --release`를 실행하면 `build/app/outputs/flutter-apk/app-release.apk`가 생성됩니다. `apksigner verify --verbose --print-certs`의 SHA-256과 업로드 키의 SHA-256을 직접 비교해야 합니다. 비밀번호·키 경로·이메일·토큰이 보이는 터미널 화면은 캡처하지 마세요.

UI 캡처 재생성: `./scripts/regenerate.sh`. 결과와 실제 API 연동 결과를 구분해 기록합니다.

iOS 챌린지 빌드 결과는 `verification/ios-build.log`를 참고하세요. Xcode 설정 화면·시뮬레이터 실행 캡처와 실제 기기의 아이콘 전후 비교는 아직 없습니다.

첨부 원본 5장은 macOS 임시 캡처 폴더의 접근 제한으로 복사하지 못했습니다. 화면에서 읽은 요구사항은 workbook에 정리했습니다.
