import 'reflect-metadata';
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import { test } from 'node:test';
import { NestFactory } from '@nestjs/core';
import { getRepositoryToken } from '@nestjs/typeorm';
import mysql from 'mysql2/promise';
import request from 'supertest';
import { AppModule } from '../dist/app.module.js';
import { Favorite } from '../dist/entity/favorite.entity.js';
import { setupApp } from '../dist/setup-app.js';
import { setupOpenApi } from '../dist/openapi.js';

void test('8주차 즐겨찾기, 트랜잭션, Swagger', { timeout: 30000 }, async () => {
  const db = await mysql.createConnection({
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT),
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
  });
  const runId = randomBytes(4).toString('hex');
  const emails = [
    'w8-' + runId + '-a@example.com',
    'w8-' + runId + '-b@example.com',
  ];
  const evidence = { database: 'MySQL', cases: [] };
  let app;
  try {
    app = await NestFactory.create(AppModule, {
      logger: false,
      abortOnError: false,
    });
    setupApp(app);
    setupOpenApi(app);
    await app.init();
    const api = request(app.getHttpServer());

    async function signup(index) {
      const credentials = {
        email: emails[index],
        password: 'Movie!' + randomBytes(8).toString('hex'),
      };
      const created = await api
        .post('/members')
        .send({ ...credentials, nickname: 'm' + index + runId })
        .expect(201);
      const login = await api.post('/auth/login').send(credentials).expect(200);
      return {
        id: created.body.result.memberId,
        token: login.body.result.accessToken,
      };
    }

    async function send(name, method, path, status, code, token, input) {
      const req = api[method](path);
      if (token) req.set('Authorization', 'Bearer ' + token);
      const result = await (input === undefined ? req : req.send(input));
      assert.equal(result.status, status, name);
      assert.deepEqual(Object.keys(result.body).sort(), [
        'code',
        'isSuccess',
        'message',
        'result',
      ]);
      assert.equal(result.body.code, code, name);
      assert.equal(result.body.isSuccess, status < 400, name);
      if (status >= 400) assert.equal(result.body.result, null, name);
      evidence.cases.push({
        name,
        method: method.toUpperCase(),
        path,
        status,
        input,
        response: result.body,
      });
      return result.body.result;
    }

    async function countRows(memberId, movieId) {
      const [[rows]] = await db.execute(
        'SELECT (SELECT COUNT(*) FROM rating WHERE member_id=? AND movie_id=?) AS ratings, (SELECT COUNT(*) FROM favorite WHERE member_id=? AND movie_id=?) AS favorites',
        [memberId, movieId, memberId, movieId],
      );
      return {
        ratings: Number(rows.ratings),
        favorites: Number(rows.favorites),
      };
    }

    const a = await signup(0);
    const b = await signup(1);
    const list = (name, token) =>
      send(name, 'get', '/favorites', 200, 'COMMON200', token);
    const status = (name, token, id) =>
      send(name, 'get', '/favorites/' + id, 200, 'COMMON200', token);
    const create = (name, id) =>
      send(name, 'post', '/favorites', 201, 'COMMON201', a.token, {
        movieId: id,
      });
    const record = (name, status, code, input) =>
      send(name, 'post', '/movie-records', status, code, a.token, input);

    for (const [method, path] of [
      ['get', '/favorites'],
      ['get', '/favorites/550'],
      ['post', '/favorites'],
      ['delete', '/favorites/550'],
      ['post', '/movie-records'],
    ]) {
      await send('인증 헤더 누락', method, path, 401, 'AUTH401_2');
    }
    await send(
      '잘못된 토큰',
      'get',
      '/favorites',
      401,
      'AUTH401_3',
      'not-a-jwt',
    );
    assert.deepEqual(await list('빈 목록 조회', a.token), []);
    assert.deepEqual(await status('등록 전 상태 조회', a.token, 550), {
      isFavorite: false,
    });
    const first = await create('즐겨찾기 등록', 550);
    assert.deepEqual(Object.keys(first).sort(), [
      'createdAt',
      'favoriteId',
      'movieId',
    ]);
    assert.equal(first.movieId, 550);
    assert.ok(Number.isSafeInteger(first.favoriteId));
    assert.equal(new Date(first.createdAt).toISOString(), first.createdAt);
    await send(
      '즐겨찾기 중복 등록',
      'post',
      '/favorites',
      409,
      'FAVORITE409_1',
      a.token,
      { movieId: 550 },
    );
    const second = await create('두 번째 즐겨찾기 등록', 551);
    assert.deepEqual(await list('최신순 목록 조회', a.token), [second, first]);
    assert.deepEqual(await status('등록 후 상태 조회', a.token, 550), {
      isFavorite: true,
    });
    assert.deepEqual(await list('다른 회원의 빈 목록', b.token), []);
    assert.deepEqual(await status('다른 회원의 상태 조회', b.token, 550), {
      isFavorite: false,
    });
    await send(
      '다른 회원의 해제 시도',
      'delete',
      '/favorites/550',
      404,
      'FAVORITE404_1',
      b.token,
    );
    assert.equal(
      await send(
        '내 즐겨찾기 해제',
        'delete',
        '/favorites/550',
        200,
        'COMMON200',
        a.token,
      ),
      null,
    );
    assert.deepEqual(await status('해제 후 상태 조회', a.token, 550), {
      isFavorite: false,
    });
    await send(
      '이미 해제한 영화',
      'delete',
      '/favorites/550',
      404,
      'FAVORITE404_1',
      a.token,
    );
    await send(
      '잘못된 영화 ID 경로',
      'get',
      '/favorites/0',
      400,
      'COMMON400',
      a.token,
    );
    await send(
      '잘못된 영화 ID 본문',
      'post',
      '/favorites',
      400,
      'COMMON400',
      a.token,
      { movieId: '550' },
    );
    await send(
      '회원 ID 본문 주입 차단',
      'post',
      '/favorites',
      400,
      'COMMON400',
      a.token,
      { movieId: 550, memberId: b.id },
    );

    const both = await record('영화 기록 동시 저장', 201, 'COMMON201', {
      movieId: 552,
      score: 5,
      comment: '다시 보고 싶은 영화',
      addToFavorites: true,
    });
    assert.equal(both.rating.movieId, 552);
    assert.equal(both.rating.score, 5);
    assert.equal(both.rating.comment, '다시 보고 싶은 영화');
    assert.equal(both.favorite.movieId, 552);
    assert.deepEqual(await countRows(a.id, 552), { ratings: 1, favorites: 1 });
    const ratingOnly = await record('평점만 저장', 201, 'COMMON201', {
      movieId: 553,
      score: 4,
      addToFavorites: false,
    });
    assert.equal(ratingOnly.favorite, null);
    assert.equal(ratingOnly.rating.comment, null);
    await record('중복 평점은 즐겨찾기를 만들지 않음', 409, 'RATING409_1', {
      movieId: 553,
      score: 4,
      addToFavorites: true,
    });
    assert.deepEqual(await countRows(a.id, 553), { ratings: 1, favorites: 0 });
    await record('즐겨찾기 실패로 롤백', 409, 'FAVORITE409_1', {
      movieId: 551,
      score: 5,
      addToFavorites: true,
    });
    assert.deepEqual(await countRows(a.id, 551), { ratings: 0, favorites: 1 });
    await record('즐겨찾기 여부 필수', 400, 'COMMON400', {
      movieId: 554,
      score: 5,
    });
    await record('즐겨찾기 여부 문자열 거부', 400, 'COMMON400', {
      movieId: 554,
      score: 5,
      addToFavorites: 'true',
    });
    await record('평점 범위 검증', 400, 'COMMON400', {
      movieId: 554,
      score: 6,
      addToFavorites: false,
    });
    await record('코멘트 길이 검증', 400, 'COMMON400', {
      movieId: 554,
      score: 5,
      comment: 'x'.repeat(501),
      addToFavorites: false,
    });
    assert.deepEqual(await countRows(a.id, 554), { ratings: 0, favorites: 0 });
    evidence.databaseChecks = {
      committed: await countRows(a.id, 552),
      ratingOnly: await countRows(a.id, 553),
      rollback: await countRows(a.id, 551),
    };

    const favorites = app.get(getRepositoryToken(Favorite));
    const save = favorites.save.bind(favorites);
    let atSave = 0;
    let release;
    const bothAtSave = new Promise((resolve) => {
      release = resolve;
    });
    favorites.save = async (favorite) => {
      if (favorite.movieId === '555') {
        atSave++;
        if (atSave === 2) release();
        await bothAtSave;
      }
      return save(favorite);
    };
    try {
      const requests = Array.from({ length: 2 }, () =>
        api
          .post('/favorites')
          .set('Authorization', 'Bearer ' + a.token)
          .send({ movieId: 555 }),
      );
      const results = await Promise.all(requests);
      evidence.concurrentFavorite = results.map(({ status, body }) => ({
        status,
        code: body.code,
      }));
      assert.deepEqual(results.map(({ status }) => status).sort((a, b) => a - b), [201, 409]);
      assert.equal(
        results.find(({ status }) => status === 409).body.code,
        'FAVORITE409_1',
      );
      assert.deepEqual(await countRows(a.id, 555), {
        ratings: 0,
        favorites: 1,
      });
    } finally {
      favorites.save = save;
    }

    const docs = (await api.get('/docs-json').expect(200)).body;
    const ui = await api.get('/docs/').expect(200);
    assert.match(ui.text, /Swagger UI/i);
    assert.equal(docs.components.securitySchemes.bearer.scheme, 'bearer');
    const routes = [
      ['/favorites', 'post', 201],
      ['/favorites', 'get', 200],
      ['/favorites/{movieId}', 'get', 200],
      ['/favorites/{movieId}', 'delete', 200],
      ['/movie-records', 'post', 201],
    ];
    for (const [path, method, status] of routes) {
      const operation = docs.paths[path][method];
      assert.deepEqual(operation.security, [{ bearer: [] }]);
      assert.ok(operation.responses[status].content['application/json'].schema);
      assert.ok(
        operation.responses[401].content[
          'application/json'
        ].schema.properties.code.enum.includes('AUTH401_2'),
      );
    }
    assert.equal(docs.paths['/auth/login'].post.security, undefined);
    assert.deepEqual(docs.paths['/members/me'].get.security, [{ bearer: [] }]);
    const movieRecord = docs.paths['/movie-records'].post;
    const inputSchema =
      movieRecord.requestBody.content['application/json'].schema;
    assert.deepEqual(inputSchema.required, [
      'movieId',
      'score',
      'addToFavorites',
    ]);
    assert.equal(inputSchema.additionalProperties, false);
    assert.deepEqual(
      movieRecord.responses[409].content['application/json'].schema.properties
        .code.enum,
      ['RATING409_1', 'FAVORITE409_1'],
    );
    evidence.swagger = {
      url: '/docs/',
      operations: routes.map(
        ([path, method]) => method.toUpperCase() + ' ' + path,
      ),
    };

    if (process.env.WEEK08_EVIDENCE === '1') {
      const output = new URL('../docs/evidence/week08/', import.meta.url);
      await mkdir(output, { recursive: true });
      await writeFile(
        new URL('mysql-http.json', output),
        JSON.stringify(evidence, null, 2) + '\n',
      );
    }
  } finally {
    try {
      await db.execute(
        'DELETE f FROM favorite f JOIN member m ON f.member_id=m.member_id WHERE m.email IN (?,?)',
        emails,
      );
      await db.execute(
        'DELETE r FROM rating r JOIN member m ON r.member_id=m.member_id WHERE m.email IN (?,?)',
        emails,
      );
      await db.execute('DELETE FROM member WHERE email IN (?,?)', emails);
    } finally {
      await db.end();
      await app?.close();
    }
  }
});
