import 'reflect-metadata';
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { FavoriteService } from '../dist/service/favorite.service.js';
import { RatingService } from '../dist/service/rating.service.js';

const members = { existsBy: async ({ memberId }) => memberId === '1' };
const savedAt = new Date('2026-09-06T12:00:00.000Z');

const matchesError = (status, code) => (error) =>
  error.getStatus() === status && error.getResponse().code === code;

void test('FavoriteService는 이미 저장한 영화에 FAVORITE409_1을 반환하고 다시 쓰지 않는다', async (t) => {
  const save = t.mock.fn(async (favorite) => ({
    ...favorite,
    favoriteId: '7',
    createdAt: savedAt,
  }));
  const favorites = {
    existsBy: t.mock.fn(async () => true),
    save,
    create: (favorite) => favorite,
  };
  await assert.rejects(
    new FavoriteService(favorites, members).create('1', { movieId: 550 }),
    matchesError(409, 'FAVORITE409_1'),
  );
  assert.deepEqual(favorites.existsBy.mock.calls[0].arguments, [
    { member: { memberId: '1' }, movieId: '550' },
  ]);
  assert.equal(save.mock.callCount(), 0);
});

void test('FavoriteService는 새 영화를 회원 ID와 함께 저장하고 응답 DTO를 반환한다', async (t) => {
  const save = t.mock.fn(async (favorite) => ({
    ...favorite,
    favoriteId: '7',
    createdAt: savedAt,
  }));
  const favorites = {
    existsBy: async () => false,
    save,
    create: (favorite) => favorite,
  };
  const result = await new FavoriteService(favorites, members).create('1', {
    movieId: 550,
  });
  assert.deepEqual(save.mock.calls[0].arguments, [
    { member: { memberId: '1' }, movieId: '550' },
  ]);
  assert.deepEqual(result, {
    favoriteId: 7,
    movieId: 550,
    createdAt: savedAt.toISOString(),
  });
});

void test('RatingService는 같은 영화의 평점 중복 등록에 RATING409_1을 반환한다', async (t) => {
  const save = t.mock.fn(async (rating) => ({
    ...rating,
    ratingId: '3',
    createdAt: savedAt,
    updatedAt: savedAt,
  }));
  const ratings = {
    existsBy: async () => true,
    save,
    create: (rating) => rating,
  };
  await assert.rejects(
    new RatingService(ratings, members).create('1', { movieId: 550, score: 4 }),
    matchesError(409, 'RATING409_1'),
  );
  assert.equal(save.mock.callCount(), 0);
});

void test('RatingService는 다른 회원의 평점을 수정하면 RATING403_1을 반환한다', async (t) => {
  const update = t.mock.fn();
  const ratings = {
    findOne: async () => ({ member: { memberId: '2' } }),
    update,
  };
  await assert.rejects(
    new RatingService(ratings, members).update('1', '3', { score: 5 }),
    matchesError(403, 'RATING403_1'),
  );
  assert.equal(update.mock.callCount(), 0);
});
