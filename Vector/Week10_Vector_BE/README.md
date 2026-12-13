# 10주차 백엔드 — NestJS MovieLog

## 현재 API 주소

- 로컬 API: http://127.0.0.1:3010
- Swagger UI: http://127.0.0.1:3010/docs
- OpenAPI: http://127.0.0.1:3010/docs/openapi.json
- DB 상태: http://127.0.0.1:3010/health

**공개 배포 URL은 아직 없습니다.** AWS 계정 연결과 기존 EC2/RDS가 없어 리소스를 생성하지 않았습니다. 위 주소는 이 Mac에서만 접근할 수 있습니다. 전용 로컬 MySQL과 API 프로세스를 실행해 두었으며 컴퓨터·프로세스를 종료하면 다시 시작해야 합니다.

## 정리한 파일

- project/: week09_Vector_be 브랜치에서 복원한 앱과 10주차 운영 설정
- screenshots/: 실제 실행 로그·HTTP 응답의 브라우저 보고서와 실제 Swagger 캡처 8장
- verification/: 빌드·테스트·HTTP 검증 원본 로그/JSON, troubleshooting.md
- deploy/: EC2/RDS 검토용 CloudFormation 템플릿, systemd, nginx, 배포·비용·정리 절차
- workbook/: 첨부 요구사항 요약
- API_URL.txt: 주소 모음

## 검증 결과

| 항목 | 결과 |
|---|---|
| NestJS 빌드 | 성공 |
| 9주차 unit/integration | 14/14 통과 |
| 운영 설정 안전장치 테스트 | 3/3 통과 |
| 실제 로컬 HTTP 요청 | 11개 통과 |
| 브라우저 프론트 Origin에서 JWT 응답 읽기 | 통과 |
| 허용하지 않은 Origin | CORS 허용 헤더 없음 확인 |
| MySQL 실제 저장·중복 제약 | 평점/즐겨찾기 각 1행 및 409 확인 |
| 로컬 /health, /docs | 200 확인 |
| EC2/RDS, 외부 HTTP URL | 미검증·미배포 |
| 원격 세션 종료 후 systemd 생존 | 미검증 |
| AWS 실제 청구 비용 | 계정 미연결로 확인 불가 |
| CloudFormation AWS 검증·실행 | 미실행 |

캡처 01~07은 실제 결과를 표시한 브라우저 보고서입니다. Postman·터미널 UI를 가장하지 않았습니다. 08은 실행 중인 서버의 Swagger UI입니다. 개인정보·JWT·비밀번호는 마스킹했습니다. 테스트 대역 기반 회귀 테스트와 실제 MySQL HTTP 검증을 구분했습니다.

## API 경로

| 용도 | 메서드·경로 | 인증 |
|---|---|---|
| 회원가입 | POST /v7/members | 없음 |
| 로그인 | POST /v7/auth/login | 없음 |
| 내 정보 | GET /v7/members/me | Bearer JWT |
| 내 정보 수정 | PATCH /v7/members/me | Bearer JWT |
| 평점 생성 | POST /v8/ratings | Bearer JWT |
| 평점 수정·삭제 | PATCH 또는 DELETE /v8/ratings/:id | Bearer JWT |
| 즐겨찾기 생성·목록 | POST 또는 GET /v8/favorites | Bearer JWT |
| 즐겨찾기 확인·해제 | GET 또는 DELETE /v8/favorites/:movieId | Bearer JWT |
| 통합 기록 | POST /v8/movie-records | Bearer JWT |

기존 앱 호환을 위해 prefix 없는 경로와 /v7·/v8 별칭도 유지합니다. 인증 토큰은 로그인 응답으로 받아 Authorization 헤더에만 전달합니다.

## 개발·운영 설정

로컬 .env는 무작위 비밀번호·JWT_SECRET을 사용하며 Git 제외입니다. 기존 MySQL은 건드리지 않고 project/.runtime/mysql의 별도 DB를 3307 포트로 실행합니다. 앱 DB 사용자는 DML 권한만 갖습니다. 운영 예제는 .env.production.example입니다. 운영 RDS는 CA 검증 TLS를 필수로 하고 synchronize와 migrationsRun을 끕니다. 신규 스키마는 work/week10-schema.sql을 명시적으로 1회 적용합니다.

운영 호스트에서는 systemd가 API를 관리하고 nginx가 80 포트에서 내부 3000 포트로 전달합니다. deploy/README.md를 참고하세요. 이번 작업에서 AWS 리소스 생성이나 요금 발생 작업은 수행하지 않았습니다.

## 재실행

project에서 npm ci와 npm run setup:swagger를 먼저 실행합니다. Node.js 24, MySQL, Apache htpasswd가 필요합니다.

현재처럼 .runtime/mysql과 .env가 준비되어 있으면 다음을 각각 별도 터미널에서 실행합니다. 이미 실행 중이라면 중복 실행하지 마세요.

```sh
cd project
mysqld --no-defaults --datadir="$PWD/.runtime/mysql" --socket="$PWD/.runtime/mysql.sock" --port=3307 --bind-address=127.0.0.1 --mysqlx=OFF --pid-file="$PWD/.runtime/mysql.pid"
```

```sh
cd project
npm run build
npm run start:prod
```

로컬 DB를 처음 준비할 때만 빈 .runtime/mysql을 mysqld --initialize-insecure로 초기화하고 node work/setup-local.cjs를 실행합니다. setup-local은 앱 DB 비밀번호와 .env를 다시 만들므로 실행 중인 API를 먼저 중지한 후 재시작해야 합니다.

검증·캡처 재생성은 project에서 bash scripts/regenerate.sh를 실행합니다. 서버·DB가 켜져 있고 브라우저 CORS 검증용 8080 포트가 비어 있어야 합니다. 스크립트는 격리된 로컬 DB에 새로운 테스트 회원과 기록을 추가합니다.

프론트에서 이 서버를 사용할 때:

```sh
flutter run --dart-define=MEMBER_API_URL=http://127.0.0.1:3010
```

Android 에뮬레이터·실기기는 127.0.0.1이 Mac을 가리키지 않으므로 호스트 접근 주소와 네트워크 설정을 별도로 지정해야 합니다.

## 짧은 회고

9주차의 테스트 통과만으로 배포 완료를 주장할 수 없었습니다. 독립된 MySQL과 실제 HTTP·브라우저 CORS 검증을 추가해 로컬 연동을 확인했고, 운영 DB 권한·TLS·프로세스 관리 설정을 분리했습니다. 남은 핵심은 AWS 연결, EC2/RDS 실제 생성, 외부 URL 검증, 비용 확인입니다. 비용과 정리 계획은 deploy/README.md에 기록했습니다.
