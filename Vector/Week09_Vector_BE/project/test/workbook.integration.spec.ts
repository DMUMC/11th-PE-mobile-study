import { createFixture, send } from './support/fixture';
import { openApiDocument } from '../src/docs/openapi';
describe('실제 Nest HTTP 파이프라인 / fixture DB', () => {
  let f: Awaited<ReturnType<typeof createFixture>>;
  beforeAll(async () => {
    f = await createFixture();
  });
  afterAll(async () => {
    await f?.close();
  });
  test('토큰 없는 POST /ratings는 401 / AUTH401_1', async () => {
    const r = await send(f.app.getHttpServer(), 'POST', '/ratings', {
      movieId: 550,
      score: 5,
    });
    expect(r.status).toBe(401);
    expect(r.body).toMatchObject({ code: 'AUTH401_1' });
  });
  test('유효 JWT 평점 등록 201, 반복 요청 409 / RATING409_1', async () => {
    const r = await send(
      f.app.getHttpServer(),
      'POST',
      '/ratings',
      { movieId: 550, score: 5 },
      f.token,
    );
    expect(r.status).toBe(201);
    expect(r.body).toMatchObject({ memberId: 1 });
    const d = await send(
      f.app.getHttpServer(),
      'POST',
      '/ratings',
      { movieId: 550, score: 4 },
      f.token,
    );
    expect(d.status).toBe(409);
    expect(d.body).toMatchObject({ code: 'RATING409_1' });
  });
  test('타인의 JWT 수정은 403 / RATING403_1', async () => {
    const r = await send(
      f.app.getHttpServer(),
      'PATCH',
      '/ratings/1',
      { score: 2 },
      f.other,
    );
    expect(r.status).toBe(403);
    expect(r.body).toMatchObject({ code: 'RATING403_1' });
  });
  test('즐겨찾기 생성 201, 중복 409 / FAVORITE409_1', async () => {
    const a = await send(
      f.app.getHttpServer(),
      'POST',
      '/favorites',
      { movieId: 550 },
      f.token,
    );
    expect(a.status).toBe(201);
    const b = await send(
      f.app.getHttpServer(),
      'POST',
      '/favorites',
      { movieId: 550 },
      f.token,
    );
    expect(b.status).toBe(409);
    expect(b.body).toMatchObject({ code: 'FAVORITE409_1' });
  });
  test('즐겨찾기 목록·여부·해제·계정 분리', async () => {
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/favorites',
          undefined,
          f.token,
        )
      ).status,
    ).toBe(200);
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/favorites/550',
          undefined,
          f.token,
        )
      ).body,
    ).toMatchObject({ favorite: true });
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/favorites/550',
          undefined,
          f.other,
        )
      ).body,
    ).toMatchObject({ favorite: false });
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'DELETE',
          '/favorites/550',
          undefined,
          f.token,
        )
      ).status,
    ).toBe(200);
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/favorites/550',
          undefined,
          f.token,
        )
      ).body,
    ).toMatchObject({ favorite: false });
  });
  test('트랜잭션 성공 응답에 rating과 favorite 동시 포함', async () => {
    const r = await send(
      f.app.getHttpServer(),
      'POST',
      '/movie-records',
      {
        movieId: 157336,
        score: 5,
        comment: '기억에 남는 영화',
        addToFavorites: true,
      },
      f.token,
    );
    expect(r.status).toBe(201);
    expect(r.body).toMatchObject({
      rating: { movieId: 157336, score: 5 },
      favorite: { movieId: 157336 },
    });
  });
  test('두 번째 저장 중복 실패 시 새 평점 롤백', async () => {
    await send(
      f.app.getHttpServer(),
      'POST',
      '/favorites',
      { movieId: 27205 },
      f.token,
    );
    const r = await send(
      f.app.getHttpServer(),
      'POST',
      '/movie-records',
      { movieId: 27205, score: 4, addToFavorites: true },
      f.token,
    );
    expect(r.status).toBe(409);
    expect(
      f.ratings.rows.some((r) => r.memberId === 1 && r.movieId === 27205),
    ).toBe(false);
  });
  test('addToFavorites=false이면 favorite=null', async () => {
    const r = await send(
      f.app.getHttpServer(),
      'POST',
      '/movie-records',
      { movieId: 603, score: 4, addToFavorites: false },
      f.token,
    );
    expect(r.status).toBe(201);
    expect(r.body).toMatchObject({ favorite: null });
  });
  test('body·query memberId 주입 거절', async () => {
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'POST',
          '/favorites',
          { movieId: 551, memberId: 2 },
          f.token,
        )
      ).status,
    ).toBe(400);
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/favorites?memberId=2',
          undefined,
          f.token,
        )
      ).status,
    ).toBe(400);
  });
  test('프로필 PATCH me 반영·중복 닉네임 409', async () => {
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'PATCH',
          '/members/me',
          { nickname: 'Vector2' },
          f.token,
        )
      ).body,
    ).toMatchObject({ nickname: 'Vector2' });
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'PATCH',
          '/members/me',
          { nickname: 'Other' },
          f.token,
        )
      ).status,
    ).toBe(409);
  });
  test('v7·v8 경로 별칭과 만료 대상 형식 오류 코드', async () => {
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/v7/members/me',
          undefined,
          f.token,
        )
      ).status,
    ).toBe(200);
    expect(
      (
        await send(
          f.app.getHttpServer(),
          'GET',
          '/v8/favorites',
          undefined,
          f.token,
        )
      ).status,
    ).toBe(200);
    const r = await send(
      f.app.getHttpServer(),
      'GET',
      '/favorites',
      undefined,
      'invalid',
    );
    expect(r.status).toBe(401);
    expect(r.body).toMatchObject({ code: 'AUTH401_2' });
  });
  test('문서에 필수 설명·토큰·실패 코드가 있다', () => {
    expect(openApiDocument.paths['/ratings'].post).toMatchObject({
      summary: '평점 등록',
      security: [{ bearerAuth: [] }],
    });
    expect(
      openApiDocument.paths['/members/{memberId}/ratings'].get,
    ).toMatchObject({ security: [] });
  });
});
