import { Repository } from 'typeorm';
import { RatingsService } from '../src/movielog/ratings.service';
import { Rating } from '../src/movielog/rating.entity';
import { Member } from '../src/movielog/member.entity';
describe('평점 단위 테스트', () => {
  test('중복 평점은 409 / RATING409_1이고 저장하지 않는다', async () => {
    const ratings = {
        existsBy: jest.fn().mockResolvedValue(true),
        save: jest
          .fn()
          .mockResolvedValue({ id: 2, memberId: 1, movieId: 550, score: 5 }),
      },
      members = { existsBy: jest.fn().mockResolvedValue(true) };
    const s = new RatingsService(
      ratings as unknown as Repository<Rating>,
      members as unknown as Repository<Member>,
    );
    await expect(s.create(1, { movieId: 550, score: 5 })).rejects.toMatchObject(
      { response: { statusCode: 409, code: 'RATING409_1' } },
    );
    expect(ratings.save).not.toHaveBeenCalled();
  });
  test('타인의 평점 수정은 403 / RATING403_1이고 변경하지 않는다', async () => {
    const ratings = {
      findOneBy: jest
        .fn()
        .mockResolvedValue({ id: 1, memberId: 2, movieId: 550, score: 4 }),
      update: jest.fn(),
    };
    const s = new RatingsService(
      ratings as unknown as Repository<Rating>,
      {} as Repository<Member>,
    );
    await expect(s.update(1, 1, 5)).rejects.toMatchObject({
      response: { statusCode: 403, code: 'RATING403_1' },
    });
    expect(ratings.update).not.toHaveBeenCalled();
  });
});
