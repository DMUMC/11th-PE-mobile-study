# 9주차 백엔드

코드: project/ · 증거: evidence/ · PNG: screenshots/

즐겨찾기 등록·목록·여부·해제와 영화 기록의 평점/즐겨찾기 트랜잭션을 재구성했습니다. JWT에서 회원을 식별하고 body/query memberId 주입은 거절합니다. 9주차 즐겨찾기 중복 코드는 FAVORITE409_1입니다.

프로필 PATCH me, createdAt, 평점 comment를 포함하여 재구성된 FE와의 계약도 연결했습니다. /v7·/v8·prefix 없는 API 경로가 모두 동작합니다. 실제 DB에서는 먼저 스키마를 적용해야 합니다.

## 검증

빌드 및 단위 테스트 2개·통합 테스트 12개가 통과했습니다. 통합 검증은 실제 Node HTTP parser → Nest 라우터 → JWT Guard → DTO → Controller → Service를 실행하지만, Repository와 트랜잭션 DB는 테스트 대역입니다. 실제 MySQL 검증으로 표현하지 않습니다.

9주차 요구사항인 중복 검사를 임시 제거하는 변이 검증도 실행했습니다. 409 / RATING409_1을 기대한 테스트가 성공 응답을 받아 실패했고, 원본을 복구한 후 14개 테스트가 다시 통과했습니다. 원본 실패·성공 로그와 복구 여부는 evidence/에 있습니다.

## 실행

```zsh
cd project
npm ci
cp -n .env.example .env
# 로컬 테스트 DB 접속정보와 32바이트 이상 JWT_SECRET 설정
npm run start:dev
```

새 DB는 work/bookdb-schema.sql → work/week06-schema.sql → work/schema-restored.sql을 적용합니다. 기존 DB는 이미 있는 컬럼의 ALTER를 건너뛰어야 합니다. synchronize=false를 유지합니다.

Postman collection: project/work/workbook.postman_collection.json. baseUrl·email·password를 로컬 환경 변수로 설정합니다. 로그인 후 accessToken을 자동 저장합니다. 토큰이나 비밀번호를 내보낸 파일/캡처에 포함하지 않습니다.

## 증거 재생성

```zsh
cd project
./scripts/regenerate.sh
```

Python Pillow가 필요합니다. 두 BE 형제 폴더 구조를 유지하면 8주차 API 결과 이미지와 현재 프로젝트의 테스트 로그 이미지를 생성합니다. 현재 PNG는 실제 검증 로그/응답을 렌더링한 자료이며 Postman 화면이 아닙니다.

## Swagger

문서: http://127.0.0.1:3000/docs · OpenAPI: /docs/openapi.json

평점/내 정보/즐겨찾기의 설명, JWT 필요 여부, 실패 HTTP 상태와 code를 작성했습니다. Swagger UI는 공식 swagger-ui-dist를 사용하며 별도 설치가 필요합니다.

```zsh
cd project
./scripts/complete_swagger_capture.sh
```

공식 UI와 playwright-core를 설치하고, 설치된 Chrome에서 실제 Swagger UI를 열어 Authorize 버튼으로 토큰을 넣고 즐겨찾기 201·중복 409 화면을 생성하는 스크립트입니다. 테스트 Repository를 사용한다고 화면에 명시하며 JWT는 캡처에서 가립니다. 현재 해당 패키지가 없어 이 경로는 실행 검증되지 않았고 실제 Swagger UI PNG 4장은 미생성입니다. 테스트 증거 PNG 2장만 현재 저장되어 있습니다.
