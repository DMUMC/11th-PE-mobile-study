import 'reflect-metadata';
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import { test } from 'node:test';
import { NestFactory } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { getRepositoryToken } from '@nestjs/typeorm';
import { compare } from 'bcrypt';
import mysql from 'mysql2/promise';
import request from 'supertest';
import { AppModule } from '../dist/app.module.js';
import { Member } from '../dist/entity/member.entity.js';
import { Rating } from '../dist/entity/rating.entity.js';
import { setupApp } from '../dist/setup-app.js';

void test(
  '7주차 실제 HTTP·MySQL 인증·인가 및 쓰기 검증',
  { timeout: 30000 },
  async () => {
    const connection = await mysql.createConnection({
      host: process.env.DB_HOST,
      port: Number(process.env.DB_PORT),
      user: process.env.DB_USER,
      password: process.env.DB_PASSWORD,
      database: process.env.DB_NAME,
    });
    const nonce = randomBytes(4).toString('hex');
    const testEmail = (label) => `week06-${nonce}-${label}@example.com`;
    const signup = (label) => ({
      email: testEmail(label),
      nickname: `${label}${nonce}`,
      password: 'Movie!2026',
    });
    const memberA = signup('a');
    const memberB = signup('b');
    const evidence = { database: 'MySQL', cases: [], races: [] };
    let app;
    try {
      app = await NestFactory.create(AppModule, {
        logger: false,
        abortOnError: false,
      });
      setupApp(app);
      await app.init();
      const api = request(app.getHttpServer());
      async function send(name, method, path, status, body, code, token) {
        const req = api[method.toLowerCase()](path);
        if (token) req.set('Authorization', `Bearer ${token}`);
        const response = await (body === undefined ? req : req.send(body));
        const input = body?.password ? { ...body, password: '***' } : body;
        const accessToken = response.body?.result?.accessToken;
        const output = accessToken
          ? {
              ...response.body,
              result: { ...response.body.result, accessToken: '[redacted]' },
            }
          : response.body;
        evidence.cases.push({
          name,
          method,
          path,
          input,
          status: response.status,
          response: output,
        });
        assert.equal(response.status, status, name);
        if (code) {
          assert.deepEqual(Object.keys(response.body).sort(), [
            'code',
            'isSuccess',
            'message',
            'result',
          ]);
          assert.equal(response.body.code, code, name);
          assert.equal(response.body.isSuccess, status < 400);
          assert.equal(typeof response.body.message, 'string');
          if (status >= 400) assert.equal(response.body.result, null);
        }
        return response;
      }

      await send(
        '회원가입 DTO 오류',
        'POST',
        '/members',
        400,
        {
          email: 'invalid',
          nickname: 'a',
          password: 'weak',
        },
        'COMMON400',
      );
      await send(
        'bcrypt UTF-8 제한',
        'POST',
        '/members',
        400,
        {
          ...memberA,
          password: 'Aa1!' + '가'.repeat(24),
        },
        'COMMON400',
      );
      const registered = await send(
        '회원가입',
        'POST',
        '/members',
        201,
        memberA,
        'COMMON201',
      );
      const memberId = registered.body.result.memberId;
      assert.deepEqual(registered.body.result, {
        memberId,
        email: memberA.email,
        nickname: memberA.nickname,
      });
      const [[stored]] = await connection.execute(
        'SELECT password FROM member WHERE member_id = ?',
        [memberId],
      );
      assert.equal(stored.password.length, 60);
      assert.notEqual(stored.password, memberA.password);
      assert.equal(await compare(memberA.password, stored.password), true);
      evidence.passwordHash = {
        algorithm: 'bcrypt',
        length: 60,
        matches: true,
      };
      const second = await send(
        '다른 회원 가입',
        'POST',
        '/members',
        201,
        memberB,
        'COMMON201',
      );
      const otherId = second.body.result.memberId;
      await send(
        '이메일 중복',
        'POST',
        '/members',
        409,
        {
          ...signup('dup'),
          email: memberA.email,
        },
        'MEMBER4091',
      );
      await send(
        '닉네임 중복',
        'POST',
        '/members',
        409,
        {
          ...signup('dup'),
          nickname: memberA.nickname,
        },
        'MEMBER4092',
      );

      const ratings = '/ratings';
      const listPath = `/members/${memberId}/ratings`;
      const login = (account) => ({
        email: account.email,
        password: account.password,
      });
      const loginA = await send(
        '회원 A 로그인',
        'POST',
        '/auth/login',
        200,
        login(memberA),
        'COMMON200',
      );
      const loginB = await send(
        '회원 B 로그인',
        'POST',
        '/auth/login',
        200,
        login(memberB),
        'COMMON200',
      );
      const tokenA = loginA.body.result.accessToken;
      const tokenB = loginB.body.result.accessToken;
      assert.equal(loginA.body.result.nickname, memberA.nickname);
      assert.equal(typeof tokenA, 'string');
      const jwt = app.get(JwtService);
      const claims = jwt.verify(tokenA);
      assert.equal(claims.sub, String(memberId));
      assert.equal(claims.email, memberA.email);
      assert.ok(claims.exp > claims.iat);
      evidence.jwt = {
        algorithm: 'HS256',
        validForSeconds: claims.exp - claims.iat,
      };
      const badPassword = await send(
        '잘못된 비밀번호',
        'POST',
        '/auth/login',
        401,
        { ...login(memberA), password: 'Wrong1!' },
        'AUTH401_1',
      );
      const badEmail = await send(
        '존재하지 않는 이메일',
        'POST',
        '/auth/login',
        401,
        { ...login(memberA), email: testEmail('missing') },
        'AUTH401_1',
      );
      assert.deepEqual(badPassword.body, badEmail.body);
      const memberPath = '/members/me';
      await send(
        '토큰 없이 내 정보 조회',
        'GET',
        memberPath,
        401,
        undefined,
        'AUTH401_2',
      );
      await send(
        '유효하지 않은 토큰',
        'GET',
        memberPath,
        401,
        undefined,
        'AUTH401_3',
        'invalid.jwt.token',
      );
      const wrongSigner = new JwtService({
        secret: randomBytes(32).toString('hex'),
        signOptions: { expiresIn: 60 },
      });
      await send(
        '서명이 일치하지 않는 테스트 토큰',
        'GET',
        memberPath,
        401,
        undefined,
        'AUTH401_3',
        wrongSigner.sign({ sub: String(memberId) }),
      );
      const expired = jwt.sign({ sub: String(memberId) }, { expiresIn: -1 });
      await send(
        '만료된 토큰',
        'GET',
        memberPath,
        401,
        undefined,
        'AUTH401_4',
        expired,
      );
      const info = await send(
        '내 정보 조회',
        'GET',
        memberPath,
        200,
        undefined,
        'COMMON200',
        tokenA,
      );
      assert.deepEqual(Object.keys(info.body.result).sort(), [
        'createdAt',
        'email',
        'nickname',
      ]);
      assert.equal(info.body.result.email, memberA.email);
      await send(
        '잘못된 닉네임',
        'PATCH',
        memberPath,
        400,
        { nickname: '  ' },
        'COMMON400',
        tokenA,
      );
      await send(
        '중복 닉네임',
        'PATCH',
        memberPath,
        409,
        { nickname: memberB.nickname },
        'MEMBER409_1',
        tokenA,
      );
      const myNickname = `u${nonce}`;
      const profile = await send(
        '내 닉네임 수정',
        'PATCH',
        memberPath,
        200,
        { nickname: myNickname },
        'COMMON200',
        tokenA,
      );
      assert.deepEqual(profile.body.result, {
        ...info.body.result,
        nickname: myNickname,
      });
      const unchanged = await send(
        '같은 닉네임 유지',
        'PATCH',
        memberPath,
        200,
        { nickname: myNickname },
        'COMMON200',
        tokenA,
      );
      assert.deepEqual(unchanged.body.result, profile.body.result);
      const profileB = await send(
        '회원 B 정보 유지',
        'GET',
        memberPath,
        200,
        undefined,
        'COMMON200',
        tokenB,
      );
      assert.equal(profileB.body.result.nickname, memberB.nickname);
      const nicknameRace = await runRace(
        app.get(getRepositoryToken(Member)),
        [tokenA, tokenB].map(
          (token) => () =>
            api
              .patch(memberPath)
              .set('Authorization', `Bearer ${token}`)
              .send({ nickname: `r${nonce}` }),
        ),
        'update',
      );
      assert.equal(nicknameRace.arrivals, 2);
      assert.deepEqual(nicknameRace.driverCodes, ['ER_DUP_ENTRY']);
      const profileOutcomes = nicknameRace.responses.toSorted(
        (a, b) => a.status - b.status,
      );
      assert.deepEqual(
        profileOutcomes.map((res) => res.status),
        [200, 409],
      );
      assert.equal(profileOutcomes[1].body.code, 'MEMBER409_1');
      evidence.races.push({
        name: '프로필 닉네임',
        path: memberPath,
        driverCodes: nicknameRace.driverCodes,
        responses: profileOutcomes.map((res) => ({
          status: res.status,
          code: res.body.code,
        })),
      });
      await send(
        '요청 body에 회원 ID 거절',
        'POST',
        ratings,
        400,
        { movieId: 550, score: 5, memberId: otherId },
        'COMMON400',
        tokenA,
      );
      await send(
        '기존 회원 ID 기반 쓰기 경로 제거',
        'POST',
        listPath,
        404,
        { movieId: 550, score: 5 },
        'COMMON404',
        tokenA,
      );
      const review = {
        movieId: 550,
        score: 5,
        comment: '두 번째로 봐도 좋았어요.',
      };
      await send(
        '잘못된 별점',
        'POST',
        ratings,
        400,
        { ...review, score: 6 },
        'COMMON400',
        tokenA,
      );
      await send(
        '영화 ID 문자열',
        'POST',
        ratings,
        400,
        { ...review, movieId: '550' },
        'COMMON400',
        tokenA,
      );
      await send(
        '후기 500자 초과',
        'POST',
        ratings,
        400,
        {
          ...review,
          comment: '가'.repeat(501),
        },
        'COMMON400',
        tokenA,
      );
      await send(
        '없는 회원 평점 등록',
        'POST',
        ratings,
        404,
        review,
        'MEMBER404_1',
        jwt.sign({ sub: '9007199254740991' }),
      );
      const created = await send(
        '평점 등록',
        'POST',
        ratings,
        201,
        review,
        'COMMON201',
        tokenA,
      );
      const { ratingId, movieId, score, comment, createdAt, updatedAt } =
        created.body.result;
      assert.deepEqual({ movieId, score, comment }, review);
      assert.ok(Date.parse(createdAt));
      assert.ok(Date.parse(updatedAt));
      const item = `${ratings}/${ratingId}`;
      await send(
        '중복 평점',
        'POST',
        ratings,
        409,
        review,
        'RATING409_1',
        tokenA,
      );
      await send(
        '다른 회원 평점 수정',
        'PATCH',
        item,
        403,
        { score: 4 },
        'RATING403_1',
        tokenB,
      );
      await send(
        '다른 회원 평점 삭제',
        'DELETE',
        item,
        403,
        undefined,
        'RATING403_1',
        tokenB,
      );
      await send(
        '잘못된 평점 ID',
        'DELETE',
        `${ratings}/0`,
        400,
        undefined,
        'COMMON400',
        tokenA,
      );
      await send(
        '토큰 없이 평점 수정',
        'PATCH',
        item,
        401,
        { score: 3 },
        'AUTH401_2',
      );
      const updated = await send(
        '평점 수정',
        'PATCH',
        item,
        200,
        { score: 4, comment: null },
        'COMMON200',
        tokenA,
      );
      assert.equal(updated.body.result.ratingId, ratingId);
      assert.equal(updated.body.result.score, 4);
      assert.equal(updated.body.result.comment, null);
      const list = await send('수정한 평점 조회', 'GET', listPath, 200);
      assert.equal(list.body[0].score, 4);
      assert.equal(list.body[0].comment, null);
      const deleted = await send(
        '평점 삭제',
        'DELETE',
        item,
        200,
        undefined,
        'COMMON200',
        tokenA,
      );
      assert.equal(deleted.body.result, null);
      await send(
        '삭제한 평점 수정',
        'PATCH',
        item,
        404,
        { score: 3 },
        'RATING404_1',
        tokenA,
      );
      await send(
        '삭제한 평점 재삭제',
        'DELETE',
        item,
        404,
        undefined,
        'RATING404_1',
        tokenA,
      );
      const empty = await send('삭제 후 빈 목록', 'GET', listPath, 200);
      assert.deepEqual(empty.body, []);

      const membersRepo = app.get(getRepositoryToken(Member));
      const ratingsRepo = app.get(getRepositoryToken(Rating));
      for (const [name, repo, path, inputs, code] of [
        [
          '이메일',
          membersRepo,
          '/members',
          [signup('e'), { ...signup('f'), email: testEmail('e') }],
          'MEMBER4091',
        ],
        [
          '닉네임',
          membersRepo,
          '/members',
          [signup('n'), { ...signup('m'), nickname: signup('n').nickname }],
          'MEMBER4092',
        ],
        [
          '평점',
          ratingsRepo,
          ratings,
          [
            { movieId: 680, score: 4 },
            { movieId: 680, score: 5 },
          ],
          'RATING409_1',
        ],
      ]) {
        const outcomes = await runRace(
          repo,
          inputs.map((input) => () => {
            const req = api.post(path);
            if (path === ratings) req.set('Authorization', `Bearer ${tokenA}`);
            return req.send(input);
          }),
        );
        const responses = outcomes.responses.toSorted(
          (a, b) => a.status - b.status,
        );
        assert.deepEqual(
          responses.map((res) => res.status),
          [201, 409],
        );
        assert.equal(outcomes.arrivals, 2);
        assert.deepEqual(outcomes.driverCodes, ['ER_DUP_ENTRY']);
        assert.equal(responses[1].body.code, code);
        assert.equal(responses[1].body.result, null);
        evidence.races.push({
          name,
          method: 'POST',
          path,
          inputs: inputs.map((input) =>
            input.password ? { ...input, password: '***' } : input,
          ),
          bothReachedSave: outcomes.arrivals === 2,
          driverCodes: outcomes.driverCodes,
          responses: responses.map((res) => ({
            status: res.status,
            body: res.body,
          })),
        });
      }

      const [[count]] = await connection.execute(
        'SELECT COUNT(*) AS total FROM rating WHERE member_id = ? AND movie_id = 680',
        [memberId],
      );
      assert.equal(count.total, 1);
      evidence.duplicateRatingRows = count.total;
      if (process.env.WEEK07_EVIDENCE === '1') {
        await mkdir('docs/evidence/week07', { recursive: true });
        await writeFile(
          'docs/evidence/week07/mysql-http.json',
          JSON.stringify(evidence, null, 2) + '\n',
        );
      }
    } finally {
      try {
        const like = `week06-${nonce}-%@example.com`;
        await connection.execute(
          'DELETE rating FROM rating JOIN member USING (member_id) WHERE member.email LIKE ?',
          [like],
        );
        await connection.execute('DELETE FROM member WHERE email LIKE ?', [
          like,
        ]);
      } finally {
        await app?.close();
        await connection.end();
      }
    }
  },
);

async function runRace(repository, operations, method = 'save') {
  const write = repository[method];
  const gate = Promise.withResolvers();
  const driverCodes = [];
  let arrivals = 0;
  const timer = setTimeout(() => gate.resolve(), 2000);
  // Hold both requests after their service checks and release them into MySQL together.
  repository[method] = async function (...args) {
    arrivals += 1;
    if (arrivals === operations.length) gate.resolve();
    await gate.promise;
    try {
      return await write.apply(this, args);
    } catch (error) {
      driverCodes.push(error.driverError?.code);
      throw error;
    }
  };
  try {
    const responses = await Promise.all(
      operations.map((operation) => operation()),
    );
    return { responses, arrivals, driverCodes };
  } finally {
    clearTimeout(timer);
    repository[method] = write;
  }
}
