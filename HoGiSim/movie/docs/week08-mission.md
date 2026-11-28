# MovieLog 8주차 백엔드 미션

## 구현 내용

### 필수 미션

다섯 API 모두 `AuthGuard`가 검증한 Bearer JWT에서 회원을 식별한다. 즐겨찾기 조회와 삭제 쿼리에는 토큰의 회원 ID를 넣는다. 영화 ID는 TMDB의 양의 안전 정수다.

| Method | 경로 | 요청 | 성공 응답 |
| --- | --- | --- | --- |
| POST | `/favorites` | `{ movieId }` | 201 `COMMON201`, `{ favoriteId, movieId, createdAt }` |
| GET | `/favorites` | 없음 | 200 `COMMON200`, 최신 등록순 목록 |
| GET | `/favorites/{movieId}` | 경로의 영화 ID | 200 `COMMON200`, `{ isFavorite }` |
| DELETE | `/favorites/{movieId}` | 경로의 영화 ID | 200 `COMMON200`, `result: null` |
| POST | `/movie-records` | `{ movieId, score, comment?, addToFavorites }` | 201 `COMMON201`, `{ rating, favorite }` |

영화 기록의 평점은 1~5이고 코멘트는 최대 500자다. `addToFavorites`는 필수 불리언이다. `false`이면 평점만 저장하고 `favorite`는 `null`이다.

| 상황 | HTTP | 코드 |
| --- | --- | --- |
| 잘못된 영화 ID나 요청 본문 | 400 | `COMMON400` |
| 토큰 누락·위조 또는 만료 | 401 | `AUTH401_2`, `AUTH401_3`, `AUTH401_4` |
| 저장 대상 회원이 없음 | 404 | `MEMBER404_1` |
| 해제할 내 즐겨찾기가 없음 | 404 | `FAVORITE404_1` |
| 같은 회원이 같은 영화의 즐겨찾기를 이미 등록함 | 409 | `FAVORITE409_1` |
| 같은 회원이 같은 영화의 평점을 이미 등록함 | 409 | `RATING409_1` |

### 선택 미션

서버를 켠 뒤 `http://127.0.0.1:3001/docs/`에서 Swagger UI를 확인한다. 8주차 API의 요청·응답 예시, 실패 코드, Bearer 인증이 표시된다. 공개 API는 Bearer 헤더 없이 호출할 수 있다. OpenAPI 명세는 `/docs-json`에서 제공한다.

## 실행 화면

실제 HTTP·MySQL 응답을 이미지로 정리했다. Postman 컬렉션은 Newman으로 실행했다.

- [즐겨찾기 등록 201](evidence/week08/favorite-create.png)
- [최신 등록순 목록 200](evidence/week08/favorite-list.png)
- [영화별 즐겨찾기 여부 200](evidence/week08/favorite-status.png)
- [즐겨찾기 해제 200](evidence/week08/favorite-delete.png)
- [중복 등록 409](evidence/week08/favorite-conflict.png)
- [영화 기록 저장 201](evidence/week08/movie-record-create.png)
- [롤백 응답과 DB 조회 결과](evidence/week08/movie-record-rollback.png)
- [트랜잭션 코드](evidence/week08/transaction-code.png)
- [Swagger API 목록](evidence/week08/swagger-endpoints.png)
- [Swagger 영화 기록 요청·응답 예시](evidence/week08/swagger-record.png)

## 학습 내용

- [Favorite 엔티티](../src/entity/favorite.entity.ts)는 `BaseTimeEntity`를 상속한다. `member_id + movie_id`의 UNIQUE 제약으로 한 회원이 같은 영화를 두 번 등록하는 일을 막는다. [즐겨찾기 서비스](../src/service/favorite.service.ts)에서 회원 조건을 적용하고 [저장 함수](../src/repository/movie-writes.ts)에서 중복 검사와 저장을 담당한다.
- 평점과 즐겨찾기를 함께 선택한 사용자는 두 결과가 모두 남을 것으로 기대한다. [영화 기록 서비스](../src/service/movie-record.service.ts)는 하나의 `DataSource.transaction()` 콜백과 같은 매니저의 저장소를 사용해 어느 한쪽이 실패하면 요청 전체를 롤백한다.
- 애플리케이션 선조회는 일반적인 중복에 바로 대응한다. 두 동시 요청이 선조회를 함께 통과할 수 있어, DB의 UNIQUE 제약과 중복 오류 변환이 최종적으로 중복을 막는다.
- ACID에서 원자성은 전체 커밋 또는 전체 롤백을 뜻한다. 일관성은 제약을 지키는 상태를, 격리성은 동시 트랜잭션 사이의 가시성을, 지속성은 커밋된 데이터가 장애에도 보존되는 성질을 뜻한다. 낙관적 잠금은 주로 버전을 비교해 다른 요청이 먼저 수정한 데이터의 덮어쓰기를 방지할 때 사용한다. 이번 등록 중복은 UNIQUE 제약으로 처리했다.

## 오류와 해결 과정

1. 평점을 먼저 저장한 뒤 이미 등록된 즐겨찾기를 추가하도록 호출했다. `409 FAVORITE409_1`이 반환되고 실제 MySQL에는 해당 회원의 새 평점 0건과 기존 즐겨찾기 1건이 남았다. 반대로 기록 저장이 성공한 영화에는 평점과 즐겨찾기가 각 1건씩 남았다.
2. 같은 영화의 즐겨찾기 요청을 두 개 보내고 두 요청의 중복 선조회가 모두 끝난 뒤 실제 INSERT를 시작하도록 테스트했다. DB 제약에서 한 요청만 성공해 201과 409가 한 건씩 반환됐다.
3. Newman의 롤백 확인에서는 기존 공개 평점 목록 API의 응답이 배열이라는 기존 계약에 맞춰, 저장된 영화 ID 목록을 직접 검사했다.

## 재현 방법

`.env`와 로컬 MySQL을 준비하고 `npm run db:setup`으로 스키마를 적용한다. [8주차 Postman 컬렉션](../postman/week08-movie.postman_collection.json)은 로컬 API의 기본 주소 `http://127.0.0.1:3001`에서 실행하며 임시 회원 두 명을 생성한다. Postman에서는 Collection Runner로 위에서부터 순서대로 실행한다.

```powershell
npm test
npm run lint
npm run test:e2e:week07
npm run test:e2e:week08
# 별도 터미널에서 npm run start:dev 실행 후
npm run test:postman:week08
```

- 기존 HTTP 회귀 테스트 33개와 7·8주차 MySQL 통합 테스트 통과
- 8주차 HTTP 응답 30개, UNIQUE 경합, 세 가지 저장 결과 및 Swagger 스키마 확인
- Newman 요청 22개, 검사 76개 통과
- `WEEK08_EVIDENCE=1`로 8주차 통합 테스트를 실행하면 `docs/evidence/week08/mysql-http.json`이 생성된다.
