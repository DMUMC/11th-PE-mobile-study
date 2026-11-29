import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types';
import { createTestApp, signUpAndLogin } from './utils/test-app';

describe('Rating (e2e)', () => {
  let app: INestApplication<App>;
  let token: string;

  beforeAll(async () => {
    app = await createTestApp();
    ({ accessToken: token } = await signUpAndLogin(app, 'rate'));
  });

  afterAll(async () => {
    await app.close();
  });

  it('토큰 없이 POST /ratings → 401 AUTH401_2', async () => {
    const res = await request(app.getHttpServer())
      .post('/ratings')
      .send({ movieId: 550, score: 5 })
      .expect(401);

    expect(res.body).toMatchObject({ isSuccess: false, code: 'AUTH401_2' });
  });

  it('토큰과 함께 POST /ratings → 201 COMMON201', async () => {
    const res = await request(app.getHttpServer())
      .post('/ratings')
      .set('Authorization', `Bearer ${token}`)
      .send({ movieId: 550, score: 5, comment: '최고의 영화!' })
      .expect(201);

    expect(res.body).toMatchObject({
      isSuccess: true,
      code: 'COMMON201',
      result: { movieId: 550, score: 5, comment: '최고의 영화!' },
    });
  });
});
