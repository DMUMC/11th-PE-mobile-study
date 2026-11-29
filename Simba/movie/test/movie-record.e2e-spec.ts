import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types';
import { DataSource } from 'typeorm';
import { Favorite } from '../src/entity/favorite.entity';
import { Rating } from '../src/entity/rating.entity';
import { createTestApp, signUpAndLogin, TestMember } from './utils/test-app';

// (선택 미션) POST /movie-records의 트랜잭션 롤백을 메모리 DB에서 증명한다.
describe('MovieRecord transaction (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  let member: TestMember;

  const ratingCount = () =>
    dataSource
      .getRepository(Rating)
      .count({ where: { member: { memberId: member.memberId } } });

  beforeAll(async () => {
    app = await createTestApp();
    dataSource = app.get(DataSource);
    member = await signUpAndLogin(app, 'record');
  });

  afterAll(async () => {
    await app.close();
  });

  it('sqljs에서도 DataSource.transaction은 예외가 나면 ROLLBACK 한다', async () => {
    await expect(
      dataSource.transaction(async (manager) => {
        await manager.getRepository(Rating).save({
          member: { memberId: member.memberId },
          movieId: 1,
          score: 3,
          comment: null,
        });
        throw new Error('강제 실패');
      }),
    ).rejects.toThrow('강제 실패');

    expect(await ratingCount()).toBe(0);
  });

  it('이미 즐겨찾기한 영화에 addToFavorites: true → 409 FAVORITE409_1, 평점도 저장되지 않는다', async () => {
    const auth = `Bearer ${member.accessToken}`;

    // given: 680번 영화를 먼저 즐겨찾기해 둔다.
    await request(app.getHttpServer())
      .post('/favorites')
      .set('Authorization', auth)
      .send({ movieId: 680 })
      .expect(201);
    const before = await ratingCount();

    // when: 같은 영화에 평점 + 즐겨찾기를 한 번에 요청한다.
    // 서비스는 평점을 먼저 INSERT 한 뒤 즐겨찾기 중복을 발견하고 예외를 던진다.
    const res = await request(app.getHttpServer())
      .post('/movie-records')
      .set('Authorization', auth)
      .send({
        movieId: 680,
        score: 5,
        comment: '다시 봐도 명작',
        addToFavorites: true,
      })
      .expect(409);

    // then: 실패 code가 맞고, 먼저 INSERT 됐던 평점이 ROLLBACK 되어 개수가 그대로다.
    expect(res.body).toMatchObject({ isSuccess: false, code: 'FAVORITE409_1' });
    expect(await ratingCount()).toBe(before);

    // 공개 조회 API로 봐도 680번 평점은 없다.
    const ratings = await request(app.getHttpServer())
      .get(`/members/${member.memberId}/ratings`)
      .expect(200);
    expect(ratings.body).toMatchObject({ result: [] });
  });

  it('둘 다 성공하면 평점과 즐겨찾기가 함께 저장된다 (COMMIT)', async () => {
    const res = await request(app.getHttpServer())
      .post('/movie-records')
      .set('Authorization', `Bearer ${member.accessToken}`)
      .send({ movieId: 155, score: 4, addToFavorites: true })
      .expect(201);

    expect(res.body).toMatchObject({
      code: 'COMMON201',
      result: {
        rating: { movieId: 155, score: 4 },
        favorite: { movieId: 155 },
      },
    });
    expect(
      await dataSource.getRepository(Favorite).count({
        where: { member: { memberId: member.memberId }, movieId: 155 },
      }),
    ).toBe(1);
  });
});
