import type { Repository } from 'typeorm';
import { ApiException } from '../api-exception.js';
import type { CreateRatingDto } from '../dto/rating-write.dto.js';
import type { Favorite } from '../entity/favorite.entity.js';
import type { Member } from '../entity/member.entity.js';
import type { Rating } from '../entity/rating.entity.js';
import { writeConflict } from '../write-errors.js';

export async function requireMember(
  members: Repository<Member>,
  memberId: string,
): Promise<void> {
  if (!(await members.existsBy({ memberId }))) {
    throw new ApiException('MEMBER404_1');
  }
}

export async function saveRating(
  ratings: Repository<Rating>,
  memberId: string,
  dto: CreateRatingDto,
): Promise<Rating> {
  const key = { member: { memberId }, movieId: String(dto.movieId) };
  if (await ratings.existsBy(key)) {
    throw writeConflict('uk_rating_member_movie');
  }
  return ratings.save(
    ratings.create({
      ...key,
      score: dto.score,
      comment: dto.comment ?? null,
    }),
  );
}

export async function saveFavorite(
  favorites: Repository<Favorite>,
  memberId: string,
  movieId: string,
): Promise<Favorite> {
  const key = { member: { memberId }, movieId };
  if (await favorites.existsBy(key)) {
    throw writeConflict('uk_favorite_member_movie');
  }
  return favorites.save(favorites.create(key));
}
