# MovieLog 9주차 백엔드 미션

## 필수 미션

`/swagger-ui`에 로그인, 회원가입, 내 정보, 평점, 즐겨찾기, 영화 기록의 설명과 요청·응답 예시를 추가했다. `/docs`와 `/docs-json`에서도 같은 명세를 제공한다. 인증이 필요한 경로는 자물쇠와 Bearer JWT 스키마로 표시한다.

| API | 인증 | 문서화한 주요 오류 |
| --- | --- | --- |
| `POST /members` | 공개 | 400 `COMMON400`, 409 `MEMBER4091`·`MEMBER4092` |
| `POST /auth/login` | 공개 | 400 `COMMON400`, 401 `AUTH401_1` |
| `GET /members/me` | Bearer | 401 `AUTH401_2/3/4`, 404 `MEMBER404_1` |
| `PATCH /members/me` | Bearer | 400 `COMMON400`, 401, 404 `MEMBER404_1`, 409 `MEMBER409_1` |
| `POST /ratings` | Bearer | 400 `COMMON400`, 401, 404 `MEMBER404_1`, 409 `RATING409_1` |
| `PATCH/DELETE /ratings/{ratingId}` | Bearer | 400 `COMMON400`, 401, 403 `RATING403_1`, 404 `RATING404_1` |
| `GET /members/{memberId}/ratings` | 공개 | 400 NestJS 입력 검증 응답, 404 `MEMBER404_1` |
| `GET /favorites`, `GET/DELETE /favorites/{movieId}` | Bearer | 401 요청 인증 오류, 영화 ID 형식 400 `COMMON400`, 해제 대상 없음 404 `FAVORITE404_1` |
| `POST /favorites` | Bearer | 400 `COMMON400`, 401, 404 `MEMBER404_1`, 409 `FAVORITE409_1` |

보호 API에 공통으로 표시한 401 코드는 토큰 누락 `AUTH401_2`, 무효 `AUTH401_3`, 만료 `AUTH401_4`다. 공개 회원별 평점 조회의 200 응답은 JSON 배열이며 공개 중복 확인은 `{ available }`을 반환한다.

### 단위·통합 테스트

- [단위 테스트](../test/week09.unit.test.mjs)는 가짜 Repository로 즐겨찾기 신규 저장·중복, 평점 중복 `RATING409_1`, 타인 평점 수정 `RATING403_1`을 검증한다. 중복 또는 소유권 오류가 나면 저장·수정 메서드를 호출하지 않았는지도 확인한다.
- [통합 테스트](../test/week09.e2e.test.mjs)는 메모리 SQLite에 테스트 회원을 만들고 실제 NestJS Controller, JWT Guard, 검증 파이프, Service와 TypeORM을 호출한다. 즐겨찾기 401·201·409·해제와 평점 등록 401·201을 확인한다. 문서의 자물쇠, 성공 스키마, 실제 오류 코드의 계약도 검사한다.
- `npm test` 45개 통과. 7·8주차 실제 MySQL 통합 테스트 2개와 린트도 통과했다.

## 선택 미션

이미 즐겨찾기한 영화에 `addToFavorites: true`로 `POST /movie-records`를 보냈다. 응답은 409 `FAVORITE409_1`이었고 요청 전후 평점 개수는 같았다. 기존 즐겨찾기도 유지됐다. [롤백 통합 테스트](../test/week09.e2e.test.mjs)

[코드 제거 실험](../test/week09.mutation.mjs)은 격리된 빌드 복제본만 사용한다. 즐겨찾기 중복 검사를 제거하면 단위 테스트가 기대한 예외를 받지 못해 실패한다. 트랜잭션을 제거하면 409 응답 뒤에 평점이 남아 개수 비교가 실패한다.

## 실습 인증과 실행 화면

| 증빙 | 파일 |
| --- | --- |
| Swagger API 전체 목록 | [swagger-overview.png](evidence/week09/swagger-overview.png) |
| 즐겨찾기 등록 문서와 오류 응답 | [swagger-favorite.png](evidence/week09/swagger-favorite.png) |
| Swagger Authorize를 사용한 등록 성공과 같은 요청의 중복 오류 | [201](evidence/week09/swagger-favorite-201.png) · [409](evidence/week09/swagger-favorite-409.png) |
| 단위·통합·회귀 테스트 통과 | [test-pass.png](evidence/week09/test-pass.png) · [테스트 로그](evidence/week09/test-results.txt) |
| 중복 검사·트랜잭션 제거 시 실제 실패 메시지 | [mutation-failures.png](evidence/week09/mutation-failures.png) · [실험 로그](evidence/week09/mutation-results.txt) |

Swagger 화면에서 테스트 계정의 JWT로 요청했다. 캡처에는 Bearer 토큰이 표시되는 Curl 패널을 제외했다. 테스트 화면은 실제 실행 로그를 읽기 쉽게 이미지로 정리했다.

```powershell
npm test
npm run test:mutation:week09
npm run test:e2e:week07
npm run test:e2e:week08
npm run lint
```

운영용 백엔드를 로컬에서 실행하면 `http://127.0.0.1:3001/swagger-ui/`에서 문서를 볼 수 있다. `npm test`와 코드 제거 검증에는 별도의 MySQL 서버나 `.env`가 필요 없다.

## 트러블슈팅

### 이슈 No.1 · 통합 테스트에서 루프백 요청 실패

- **이슈** — Supertest가 테스트 서버에 접속할 때 `connect EACCES 127.0.0.1`이 반환됐다.
- **문제** — 임시 NestJS 서버에 대한 루프백 연결이 실행 환경의 네트워크 권한으로 차단됐다.
- **해결** — 루프백 연결이 허용된 환경에서 같은 테스트를 실행해 45개가 통과했다.

### 이슈 No.2 · MySQL과 SQLite의 자동 증가 규칙

- **이슈** — MySQL 스키마의 `BIGINT AUTO_INCREMENT`를 테스트 메모리 SQLite에 그대로 적용할 수 없다.
- **문제** — SQLite 자동 증가 기본 키는 `INTEGER PRIMARY KEY` 형태여야 한다.
- **해결** — 통합 테스트에서 스키마를 메모리용 SQL로 변환했다. Controller·Guard·Service·Entity는 운영 코드에서 그대로 불러오며, 실제 MySQL 호환성은 기존 통합 테스트로 확인한다. [TypeORM SQLite 문서](https://typeorm.io/docs/drivers/sqlite/)

## 학습 후기

- OpenAPI는 기계가 읽을 수 있는 API 계약이고 Swagger UI는 그 계약을 브라우저에서 탐색하고 호출할 수 있게 한다. [NestJS OpenAPI 문서](https://docs.nestjs.com/openapi/operations)
- 단위 테스트는 가짜 Repository를 놓고 한 서비스의 판단을 검증한다. Stub은 준비한 값을 반환하고 Mock은 어떤 호출이 일어났는지도 검사한다.
- 통합 테스트는 JWT 검증부터 저장과 응답까지 구성요소가 함께 동작하는지 검증한다. 준비, 실행, 관찰 순서로 테스트를 쓰면 실패한 조건을 찾기 쉽다.
- 회귀 테스트는 API 응답이나 DB 트랜잭션이 기존 계약을 지키는지 확인한다. 오류 응답과 저장 후 상태를 함께 확인해야 롤백이 빠진 경우를 발견할 수 있었다.
