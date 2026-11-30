import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import request from 'supertest';
import { createTestApp } from './support/week09-app.mjs';

let app, db, api, memberId, token;

before(async () => {
  ({ app, db } = await createTestApp());
  api = request(app.getHttpServer());
  const credentials = { email: 'movie@example.com', password: 'Example!123' };
  const signup = await api
    .post('/members')
    .send({ ...credentials, nickname: '영화팬' })
    .expect(201);
  memberId = signup.body.result.memberId;
  const login = await api.post('/auth/login').send(credentials).expect(200);
  token = login.body.result.accessToken;
});

after(async () => app?.close());

const authorized = (req) => req.auth(token, { type: 'bearer' });

void test('POST /favorites 토큰 없이 요청하면 401 AUTH401_2', async () => {
  const response = await api
    .post('/favorites')
    .send({ movieId: 550 })
    .expect(401);
  assert.equal(response.body.code, 'AUTH401_2');
});

void test('POST /favorites 로그인 회원이 등록하면 201과 TMDB 영화 ID를 반환한다', async () => {
  const response = await authorized(api.post('/favorites'))
    .send({ movieId: 551 })
    .expect(201);
  assert.equal(response.body.code, 'COMMON201');
  assert.equal(response.body.result.movieId, 551);
  assert.ok(Number.isSafeInteger(response.body.result.favoriteId));
});

void test('POST /favorites 같은 회원의 중복 등록은 409 FAVORITE409_1', async () => {
  await authorized(api.post('/favorites')).send({ movieId: 552 }).expect(201);
  const response = await authorized(api.post('/favorites'))
    .send({ movieId: 552 })
    .expect(409);
  assert.equal(response.body.code, 'FAVORITE409_1');
});

void test('GET·DELETE /favorites 등록 상태를 확인하고 해제한 영화는 목록에서 사라진다', async () => {
  const movieId = 553;
  await authorized(api.post('/favorites')).send({ movieId }).expect(201);
  const before = await authorized(api.get('/favorites/553')).expect(200);
  assert.deepEqual(before.body.result, { isFavorite: true });
  const removal = await authorized(api.delete('/favorites/553')).expect(200);
  assert.equal(removal.body.result, null);
  const after = await authorized(api.get('/favorites/553')).expect(200);
  assert.deepEqual(after.body.result, { isFavorite: false });
  const list = await authorized(api.get('/favorites')).expect(200);
  assert.ok(list.body.result.every((favorite) => favorite.movieId !== movieId));
});

void test('POST /ratings 토큰 없이 요청하면 401 AUTH401_2', async () => {
  const response = await api
    .post('/ratings')
    .send({ movieId: 554, score: 5 })
    .expect(401);
  assert.equal(response.body.code, 'AUTH401_2');
});

void test('POST /ratings 유효한 토큰으로 요청하면 201이고 회원별 목록에 저장된다', async () => {
  const body = { movieId: 554, score: 5, comment: '다시 보고 싶은 영화' };
  const response = await authorized(api.post('/ratings'))
    .send(body)
    .expect(201);
  assert.equal(response.body.code, 'COMMON201');
  for (const [key, value] of Object.entries(body))
    assert.equal(response.body.result[key], value);
  const ratings = await api
    .get('/members/' + memberId + '/ratings')
    .expect(200);
  assert.deepEqual(
    ratings.body.find((rating) => rating.movieId === 554),
    response.body.result,
  );
});

void test('POST /movie-records 즐겨찾기 중복 뒤 평점 개수가 그대로이고 기존 즐겨찾기는 남는다', async () => {
  const movieId = 555;
  await authorized(api.post('/favorites')).send({ movieId }).expect(201);
  const countRatings = async () => {
    const [{ count }] = await db.query(
      'SELECT COUNT(*) AS count FROM rating WHERE member_id = ?',
      [memberId],
    );
    return Number(count);
  };
  const before = await countRatings();
  const record = await authorized(api.post('/movie-records'))
    .send({ movieId, score: 5, addToFavorites: true })
    .expect(409);
  assert.equal(record.body.code, 'FAVORITE409_1');
  assert.equal(
    await countRatings(),
    before,
    '평점 개수는 트랜잭션 실패 전과 같아야 한다',
  );
  const check = await authorized(api.get('/favorites/555')).expect(200);
  assert.deepEqual(check.body.result, { isFavorite: true });
});

void test('OpenAPI 공개·보호 경로, 상태·오류 코드, 요청 예시가 실제 HTTP 계약과 일치한다', async () => {
  await api
    .get('/swagger-ui/')
    .expect(200)
    .expect(/Swagger UI/);
  await api.get('/docs/').expect(200);
  const { body: document } = await api.get('/swagger-ui-json').expect(200);
  const legacy = await api.get('/docs-json').expect(200);
  assert.deepEqual(legacy.body, document);
  const publicSpecs = [
    ['/members', 'post', 201],
    ['/auth/login', 'post', 200],
    ['/members/{memberId}/ratings', 'get', 200],
    ['/members/nickname/{nickname}', 'get', 200],
    ['/members/email/{email}', 'get', 200],
  ];
  const protectedSpecs = [
    ['/members/me', 'get', 200],
    ['/members/me', 'patch', 200],
    ['/ratings', 'post', 201],
    ['/ratings/{ratingId}', 'patch', 200],
    ['/ratings/{ratingId}', 'delete', 200],
    ['/favorites', 'post', 201],
    ['/favorites', 'get', 200],
    ['/favorites/{movieId}', 'get', 200],
    ['/favorites/{movieId}', 'delete', 200],
    ['/movie-records', 'post', 201],
  ];
  for (const [path, method, status] of [...publicSpecs, ...protectedSpecs]) {
    const route = document.paths[path][method];
    assert.ok(route.summary, method + ' ' + path);
    assert.ok(route.responses[status].content['application/json'].schema);
  }
  for (const [path, method] of publicSpecs)
    assert.equal(document.paths[path][method].security, undefined);
  const schema = (response) => response.content['application/json'].schema;
  const code = (response) => schema(response).properties.code.enum;
  for (const [path, method] of protectedSpecs) {
    const route = document.paths[path][method];
    assert.deepEqual(route.security, [{ bearer: [] }]);
    assert.deepEqual(code(route.responses[401]), [
      'AUTH401_2',
      'AUTH401_3',
      'AUTH401_4',
    ]);
  }
  assert.deepEqual(code(document.paths['/auth/login'].post.responses[401]), [
    'AUTH401_1',
  ]);
  assert.deepEqual(code(document.paths['/members'].post.responses[409]), [
    'MEMBER4091',
    'MEMBER4092',
  ]);
  assert.deepEqual(code(document.paths['/ratings'].post.responses[409]), [
    'RATING409_1',
  ]);
  assert.deepEqual(
    code(document.paths['/ratings/{ratingId}'].patch.responses[403]),
    ['RATING403_1'],
  );
  assert.deepEqual(code(document.paths['/favorites'].post.responses[409]), [
    'FAVORITE409_1',
  ]);
  assert.deepEqual(
    code(document.paths['/favorites/{movieId}'].delete.responses[404]),
    ['FAVORITE404_1'],
  );
  assert.equal(
    schema(document.paths['/members/{memberId}/ratings'].get.responses[200])
      .type,
    'array',
  );
  assert.deepEqual(
    schema(document.paths['/members'].post.requestBody).required,
    ['email', 'nickname', 'password'],
  );
  assert.equal(
    schema(document.paths['/auth/login'].post.requestBody).properties.email
      .example,
    'movie@example.com',
  );
});
