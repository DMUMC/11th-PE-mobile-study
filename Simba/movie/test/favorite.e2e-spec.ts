import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types';
import { createTestApp, signUpAndLogin } from './utils/test-app';

// 즐겨찾기 통합 테스트: 요청 → Guard → Pipe → Controller → Service → (메모리)DB → Filter/Interceptor
describe('Favorite (e2e)', () => {
  let app: INestApplication<App>;
  let token: string;

  beforeAll(async () => {
    app = await createTestApp();
    ({ accessToken: token } = await signUpAndLogin(app, 'fav'));
  });

  afterAll(async () => {
    await app.close();
  });

  it('토큰 없이 POST /favorites → 401 AUTH401_2', async () => {
    const res = await request(app.getHttpServer())
      .post('/favorites')
      .send({ movieId: 550 })
      .expect(401);

    expect(res.body).toMatchObject({ isSuccess: false, code: 'AUTH401_2' });
  });

  it('토큰과 함께 POST /favorites → 201 COMMON201', async () => {
    const res = await request(app.getHttpServer())
      .post('/favorites')
      .set('Authorization', `Bearer ${token}`)
      .send({ movieId: 550 })
      .expect(201);

    expect(res.body).toMatchObject({
      isSuccess: true,
      code: 'COMMON201',
      result: { movieId: 550 },
    });
  });

  it('같은 영화를 다시 POST /favorites → 409 FAVORITE409_1', async () => {
    const res = await request(app.getHttpServer())
      .post('/favorites')
      .set('Authorization', `Bearer ${token}`)
      .send({ movieId: 550 })
      .expect(409);

    expect(res.body).toMatchObject({
      isSuccess: false,
      code: 'FAVORITE409_1',
    });
  });

  it('즐겨찾기하지 않은 영화 GET /favorites/:movieId → 200 isFavorite: false', async () => {
    const res = await request(app.getHttpServer())
      .get('/favorites/680')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);

    expect(res.body).toMatchObject({
      isSuccess: true,
      code: 'COMMON200',
      result: { isFavorite: false },
    });
  });
});
