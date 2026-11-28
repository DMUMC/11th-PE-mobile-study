import { Injectable } from '@nestjs/common';
import { ApiException } from '../api-exception.js';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Member } from '../entity/member.entity.js';
import { Rating } from '../entity/rating.entity.js';

import type {
  CreateRatingDto,
  UpdateRatingDto,
} from '../dto/rating-write.dto.js';
import { writeConflict } from '../write-errors.js';
import { RatingResponseDto } from '../dto/rating-response.dto.js';
import type { RatingsQueryDto } from '../dto/ratings-query.dto.js';

@Injectable()
export class RatingService {
  constructor(
    @InjectRepository(Rating) private readonly ratings: Repository<Rating>,
    @InjectRepository(Member) private readonly members: Repository<Member>,
  ) {}

  async create(
    memberId: string,
    dto: CreateRatingDto,
  ): Promise<RatingResponseDto> {
    await this.requireMember(memberId);
    const movieId = String(dto.movieId);
    const member = { memberId };
    if (await this.ratings.existsBy({ member, movieId })) {
      throw writeConflict('uk_rating_member_movie');
    }

    const rating = await this.ratings.save(
      this.ratings.create({
        member,
        movieId,
        score: dto.score,
        comment: dto.comment ?? null,
      }),
    );
    return RatingResponseDto.from(rating);
  }

  async update(
    memberId: string,
    ratingId: string,
    dto: UpdateRatingDto,
  ): Promise<RatingResponseDto> {
    await this.requireRatingOwner(memberId, ratingId);
    const owner = { ratingId, member: { memberId } };
    const result = await this.ratings.update(owner, {
      score: dto.score,
      comment: dto.comment ?? null,
    });
    if (result.affected === 0) throw new ApiException('RATING404_1');

    const updated = await this.ratings.findOneBy(owner);
    if (!updated) throw new ApiException('RATING404_1');
    return RatingResponseDto.from(updated);
  }

  async delete(memberId: string, ratingId: string): Promise<void> {
    await this.requireRatingOwner(memberId, ratingId);
    const result = await this.ratings.delete({
      ratingId,
      member: { memberId },
    });
    if (result.affected === 0) throw new ApiException('RATING404_1');
  }

  private async requireRatingOwner(
    memberId: string,
    ratingId: string,
  ): Promise<void> {
    const rating = await this.ratings.findOne({
      where: { ratingId },
      relations: { member: true },
    });
    if (!rating) throw new ApiException('RATING404_1');
    if (rating.member.memberId !== memberId) {
      throw new ApiException('RATING403_1');
    }
  }

  private async requireMember(memberId: string): Promise<void> {
    if (!(await this.members.existsBy({ memberId }))) {
      throw new ApiException('MEMBER404_1');
    }
  }

  async getRatingsByMember(
    memberId: string,
    query: RatingsQueryDto,
  ): Promise<RatingResponseDto[]> {
    await this.requireMember(memberId);
    const paginated = query.page !== undefined || query.size !== undefined;
    const take = query.size ?? 10;
    const rows = await this.ratings.find({
      where: { member: { memberId } },
      order: { ratingId: 'DESC' },
      ...(paginated ? { skip: (query.page ?? 0) * take, take } : {}),
    });
    return rows.map((rating) => RatingResponseDto.from(rating));
  }
}
