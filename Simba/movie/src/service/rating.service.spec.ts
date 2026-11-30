import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { ErrorStatus } from '../common/error-status';
import { Member } from '../entity/member.entity';
import { Rating } from '../entity/rating.entity';
import { RatingService } from './rating.service';

// 9주차 단위 테스트: 가짜 Repository로 RatingService의 중복·권한 규칙을 검사한다.
describe('RatingService', () => {
  let service: RatingService;

  const ratingRepository = {
    exists: jest.fn(),
    findOne: jest.fn(),
    create: jest.fn(),
    save: jest.fn(),
    remove: jest.fn(),
  };
  const memberRepository = {
    exists: jest.fn(),
  };

  // memberId=1인 회원이 남긴 평점
  const ratingOf = (ownerId: number): Rating =>
    ({
      ratingId: 10,
      member: { memberId: ownerId },
      movieId: 550,
      score: 5,
      comment: '최고의 영화!',
      createdAt: new Date('2026-11-29T12:00:00.000Z'),
      updatedAt: new Date('2026-11-29T12:00:00.000Z'),
    }) as Rating;

  beforeEach(async () => {
    jest.resetAllMocks();

    const moduleRef = await Test.createTestingModule({
      providers: [
        RatingService,
        { provide: getRepositoryToken(Rating), useValue: ratingRepository },
        { provide: getRepositoryToken(Member), useValue: memberRepository },
      ],
    }).compile();

    service = moduleRef.get(RatingService);
  });

  describe('createRating', () => {
    it('처음 평점을 남기는 영화면 저장한다', async () => {
      memberRepository.exists.mockResolvedValue(true);
      ratingRepository.exists.mockResolvedValue(false);
      ratingRepository.create.mockImplementation(
        (entity: Partial<Rating>) => entity,
      );
      ratingRepository.save.mockImplementation((entity: Partial<Rating>) => ({
        ...ratingOf(1),
        ...entity,
      }));

      const result = await service.createRating(1, {
        movieId: 550,
        score: 5,
        comment: '최고의 영화!',
      });

      expect(result).toMatchObject({ ratingId: 10, movieId: 550, score: 5 });
      expect(ratingRepository.save).toHaveBeenCalledTimes(1);
    });

    it('같은 영화에 다시 등록하면 RATING409_1을 던지고 save를 호출하지 않는다', async () => {
      memberRepository.exists.mockResolvedValue(true);
      ratingRepository.exists.mockResolvedValue(true); // 이미 평점이 있다

      await expect(
        service.createRating(1, { movieId: 550, score: 4 }),
      ).rejects.toMatchObject({
        code: ErrorStatus.RATING_DUPLICATED.code, // 'RATING409_1'
        status: 409,
      });
      expect(ratingRepository.save).not.toHaveBeenCalled();
    });
  });

  describe('updateRating', () => {
    it('남의 평점을 수정하면 RATING403_1을 던지고 save를 호출하지 않는다', async () => {
      // given: 평점 10번의 주인은 회원 2번
      ratingRepository.findOne.mockResolvedValue(ratingOf(2));

      // when: 회원 1번이 수정을 시도
      await expect(
        service.updateRating(1, 10, { score: 1 }),
      ).rejects.toMatchObject({
        code: ErrorStatus.RATING_FORBIDDEN.code, // 'RATING403_1'
        status: 403,
      });
      expect(ratingRepository.save).not.toHaveBeenCalled();
    });

    it('없는 평점이면 RATING404_1을 던진다', async () => {
      ratingRepository.findOne.mockResolvedValue(null);

      await expect(
        service.updateRating(1, 404, { score: 1 }),
      ).rejects.toMatchObject({ code: ErrorStatus.RATING_NOT_FOUND.code });
    });

    it('내 평점이면 보낸 필드만 바꿔 저장한다', async () => {
      ratingRepository.findOne.mockResolvedValue(ratingOf(1));
      ratingRepository.save.mockImplementation((entity: Rating) => entity);

      const result = await service.updateRating(1, 10, { score: 3 });

      expect(result.score).toBe(3);
      expect(result.comment).toBe('최고의 영화!'); // 보내지 않은 필드는 그대로
    });
  });

  describe('deleteRating', () => {
    it('남의 평점을 삭제하면 RATING403_1을 던지고 remove를 호출하지 않는다', async () => {
      ratingRepository.findOne.mockResolvedValue(ratingOf(2));

      await expect(service.deleteRating(1, 10)).rejects.toMatchObject({
        code: ErrorStatus.RATING_FORBIDDEN.code,
      });
      expect(ratingRepository.remove).not.toHaveBeenCalled();
    });
  });
});
