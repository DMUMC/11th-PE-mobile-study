# MovieLog 7주차 백엔드 인증과 인가

로그인한 회원은 JWT로 자신의 프로필과 평점을 수정할 수 있다. 회원가입·중복 확인과 회원별 평점 조회의 경로는 유지한다. 평점 쓰기 경로에서 회원 ID를 제거하고, `AuthGuard`가 검증한 `sub`를 `@LoginMember()`로 받는다.

## API 명세

| Method | 경로 | 인증 | 정상 응답 |
| --- | --- | --- | --- |
| POST | `/auth/login` | 공개 | 200 `COMMON200`, `result.nickname`과 `result.accessToken` |
| GET | `/members/me` | Bearer | 200 `COMMON200`, 이메일·닉네임·가입 날짜 |
| PATCH | `/members/me` | Bearer | 200 `COMMON200`, 수정 후 이메일·닉네임·가입 날짜 |
| GET | `/members/{memberId}/ratings` | 공개 | 200, 평점 배열 |
| POST | `/ratings` | Bearer | 201 `COMMON201`, 평점 DTO |
| PATCH | `/ratings/{ratingId}` | Bearer | 200 `COMMON200`, 수정된 평점 DTO |
| DELETE | `/ratings/{ratingId}` | Bearer | 200 `COMMON200`, `result: null` |

로그인 요청은 `email`과 `password`를 받는다. 닉네임 수정 요청은 `nickname`만 받는다. 평점 등록 요청은 필수 `movieId`, `score`와 선택 `comment`를 받는다. 수정 요청에는 `score`와 선택 `comment`가 들어간다. 평점 쓰기 요청에 `memberId`를 넣으면 400이 반환된다.

| 상황 | status | code |
| --- | --- | --- |
| 로그인 비밀번호 오류 또는 등록되지 않은 이메일 | 401 | `AUTH401_1` |
| 토큰 누락 | 401 | `AUTH401_2` |
| 허용되지 않는 형식 또는 유효하지 않은 서명 | 401 | `AUTH401_3` |
| 토큰 만료 | 401 | `AUTH401_4` |
| 존재하지 않는 회원 | 404 | `MEMBER404_1` |
| 다른 회원이 사용하는 닉네임 | 409 | `MEMBER409_1` |
| 존재하지 않는 평점 | 404 | `RATING404_1` |
| 다른 회원의 평점 수정·삭제 | 403 | `RATING403_1` |
| 같은 영화의 평점 중복 등록 | 409 | `RATING409_1` |

## 구현 과정과 재검증

1. TypeORM의 기본 조회에서는 비밀번호 필드가 제외된다. 로그인 쿼리에서만 해시를 가져와 bcrypt로 비교하고, 이메일이 없을 때와 비밀번호가 다를 때 동일한 응답을 반환했다.
2. `JwtModule`에 HS256과 만료 시간을 설정했다. Guard는 Bearer 토큰의 서명과 만료를 검증하고, 인증된 회원 ID를 요청에 연결한다. `@LoginMember()`가 컨트롤러의 요청 객체 접근을 맡는다.
3. 프로필에는 이메일·닉네임·가입 날짜만 반환한다. 닉네임 선조회 이후 동시에 수정되는 경우에도 DB의 UNIQUE 제약에 걸린 요청을 `MEMBER409_1`로 변환했다.
4. 평점은 서비스에서 존재 여부와 작성자를 확인한다. 수정·삭제 쿼리에도 작성자 조건을 포함한다. DB 동시 등록으로 발생한 중복도 `RATING409_1`로 변환한다.

## Postman 실행

[7주차 컬렉션](../postman/week07-movie.postman_collection.json)을 가져와 Collection Runner에서 순서대로 실행한다. 기본 API 주소는 `http://127.0.0.1:3001`이다. 컬렉션은 임시 회원 A·B, 두 로그인, 프로필 조회·수정, 평점 등록과 중복, 소유권 거절, 인증 누락, 404, 본인 삭제를 확인한다.

```powershell
npm test
npm run lint
npm run test:e2e:week07
npm run test:postman:week07
```

- 공개 조회·입력 검증·CORS 회귀 테스트 33개 통과
- MySQL HTTP 테스트에서 38개 요청과 닉네임/이메일/평점 UNIQUE 경합을 확인
- Newman에서 컬렉션 요청 13개와 검사 46개 통과
- `JWT_ACCESS_EXPIRATION=60`으로 실행해 만료 전 `200 COMMON200`과 만료 후 `401 AUTH401_4`를 확인. 헤더 없이 요청하면 `401 AUTH401_2`

## HTTP 응답 증빙

아래 이미지는 로컬 MySQL에서 받은 실제 HTTP 응답을 이미지로 옮긴 것이다. 로그인 결과의 토큰 값은 마스킹했다.

- [로그인 200](evidence/week07/login-200.png)
- [토큰 누락 401](evidence/week07/missing-token-401.png)
- [다른 회원의 평점 수정 403](evidence/week07/forbidden-rating-403.png)
- [본인 평점 등록 201](evidence/week07/create-rating-201.png)
- [60초 만료 비교](evidence/week07/token-expiry-60s.png)

`WEEK07_EVIDENCE=1`로 MySQL 테스트를 실행하면 토큰과 비밀번호를 마스킹한 응답 기록을 로컬에 생성한다.
