import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import { ErrorStatus } from '../common/error-status';
import { Favorite } from '../entity/favorite.entity';
import { Member } from '../entity/member.entity';
import { FavoriteService } from './favorite.service';

// 9주차 단위 테스트: DB 없이 FavoriteService의 "규칙"만 검사한다.
// 진짜 Repository 대신 jest.fn()으로 만든 가짜 Repository를 주입한다.
describe('FavoriteService', () => {
  let service: FavoriteService;

  // 가짜 Repository. 서비스가 실제로 부르는 메서드만 만든다.
  const favoriteRepository = {
    exists: jest.fn(),
    create: jest.fn(),
    save: jest.fn(),
  };
  const memberRepository = {
    exists: jest.fn(),
  };

  beforeEach(async () => {
    jest.resetAllMocks();

    const moduleRef = await Test.createTestingModule({
      providers: [
        FavoriteService,
        // @InjectRepository(Favorite)가 찾는 토큰에 가짜 객체를 꽂는다.
        { provide: getRepositoryToken(Favorite), useValue: favoriteRepository },
        { provide: getRepositoryToken(Member), useValue: memberRepository },
      ],
    }).compile();

    service = moduleRef.get(FavoriteService);
  });

  describe('addFavorite', () => {
    it('즐겨찾기하지 않은 영화면 저장하고 응답 DTO를 돌려준다', async () => {
      // given: 회원은 있고, 이 영화는 아직 즐겨찾기하지 않았다.
      memberRepository.exists.mockResolvedValue(true);
      favoriteRepository.exists.mockResolvedValue(false);
      favoriteRepository.create.mockImplementation(
        (entity: Partial<Favorite>) => entity,
      );
      const createdAt = new Date('2026-11-29T12:00:00.000Z');
      favoriteRepository.save.mockImplementation(
        (entity: Partial<Favorite>) => ({
          ...entity,
          favoriteId: 1,
          createdAt,
        }),
      );

      // when
      const result = await service.addFavorite(1, { movieId: 550 });

      // then
      expect(result).toEqual({ favoriteId: 1, movieId: 550, createdAt });
      expect(favoriteRepository.save).toHaveBeenCalledTimes(1);
      expect(favoriteRepository.save).toHaveBeenCalledWith({
        member: { memberId: 1 },
        movieId: 550,
      });
    });

    it('이미 즐겨찾기한 영화면 FAVORITE409_1을 던지고 save를 호출하지 않는다', async () => {
      // given: 같은 회원·같은 영화의 즐겨찾기가 이미 있다.
      memberRepository.exists.mockResolvedValue(true);
      favoriteRepository.exists.mockResolvedValue(true);

      // when & then
      await expect(
        service.addFavorite(1, { movieId: 550 }),
      ).rejects.toMatchObject({
        code: ErrorStatus.FAVORITE_DUPLICATED.code, // 'FAVORITE409_1'
        status: 409,
      });
      expect(favoriteRepository.save).not.toHaveBeenCalled();
    });

    it('회원이 없으면 MEMBER404_1을 던진다', async () => {
      memberRepository.exists.mockResolvedValue(false);

      await expect(
        service.addFavorite(999, { movieId: 550 }),
      ).rejects.toMatchObject({ code: ErrorStatus.MEMBER_NOT_FOUND.code });
      expect(favoriteRepository.save).not.toHaveBeenCalled();
    });
  });

  describe('getFavoriteStatus', () => {
    it('즐겨찾기하지 않은 영화는 오류가 아니라 isFavorite: false', async () => {
      favoriteRepository.exists.mockResolvedValue(false);

      await expect(service.getFavoriteStatus(1, 550)).resolves.toEqual({
        isFavorite: false,
      });
    });
  });
});
