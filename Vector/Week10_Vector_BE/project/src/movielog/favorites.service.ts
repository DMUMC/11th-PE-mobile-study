import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';
import { Favorite } from './favorite.entity';
import { Member } from './member.entity';
import { Rating } from './rating.entity';
import { CreateMovieRecordDto } from './dto';
import { apiError, isDuplicateKey } from './api-error';
export const favoriteConflict = () =>
  apiError(409, 'FAVORITE409_1', '이미 즐겨찾기에 등록한 영화입니다.');
@Injectable()
export class FavoritesService {
  constructor(
    @InjectRepository(Favorite) private readonly repo: Repository<Favorite>,
    @InjectRepository(Member) private readonly members: Repository<Member>,
    private readonly source: DataSource,
  ) {}
  private async member(id: number) {
    if (!(await this.members.existsBy({ id })))
      throw apiError(404, 'MEMBER404_1', '회원이 없습니다.');
  }
  async create(memberId: number, movieId: number) {
    await this.member(memberId);
    try {
      return await this.repo.save({ memberId, movieId });
    } catch (e) {
      if (isDuplicateKey(e)) throw favoriteConflict();
      throw e;
    }
  }
  async list(memberId: number) {
    await this.member(memberId);
    return this.repo.find({ where: { memberId }, order: { id: 'DESC' } });
  }
  async check(memberId: number, movieId: number) {
    await this.member(memberId);
    return {
      movieId,
      favorite: await this.repo.existsBy({ memberId, movieId }),
    };
  }
  async remove(memberId: number, movieId: number) {
    await this.member(memberId);
    const { affected } = await this.repo.delete({ memberId, movieId });
    if (!affected) throw apiError(404, 'FAVORITE404_1', '즐겨찾기가 없습니다.');
    return { movieId, favorite: false };
  }
  record(memberId: number, dto: CreateMovieRecordDto) {
    // 두 저장 중 하나가 실패하면 전체를 롤백하여 불완전한 영화 기록을 막습니다.
    return this.source.transaction(async (manager) => {
      if (!(await manager.getRepository(Member).existsBy({ id: memberId })))
        throw apiError(404, 'MEMBER404_1', '회원이 없습니다.');
      let rating: Rating;
      try {
        rating = await manager
          .getRepository(Rating)
          .save({
            memberId,
            movieId: dto.movieId,
            score: dto.score,
            comment: dto.comment ?? null,
          });
      } catch (e) {
        if (isDuplicateKey(e))
          throw apiError(409, 'RATING409_1', '이미 평점을 등록한 영화입니다.');
        throw e;
      }
      let favorite: Favorite | null = null;
      if (dto.addToFavorites) {
        try {
          favorite = await manager
            .getRepository(Favorite)
            .save({ memberId, movieId: dto.movieId });
        } catch (e) {
          if (isDuplicateKey(e)) throw favoriteConflict();
          throw e;
        }
      }
      return { rating, favorite };
    });
  }
}
