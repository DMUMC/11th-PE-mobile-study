import { Injectable } from '@nestjs/common';
import { DataSource } from 'typeorm';
import { FavoriteResponseDto } from '../dto/favorite.dto.js';
import type {
  CreateMovieRecordDto,
  MovieRecordResponseDto,
} from '../dto/movie-record.dto.js';
import { RatingResponseDto } from '../dto/rating-response.dto.js';
import { Favorite } from '../entity/favorite.entity.js';
import { Member } from '../entity/member.entity.js';
import { Rating } from '../entity/rating.entity.js';
import {
  requireMember,
  saveFavorite,
  saveRating,
} from '../repository/movie-writes.js';

@Injectable()
export class MovieRecordService {
  constructor(private readonly dataSource: DataSource) {}

  create(
    memberId: string,
    dto: CreateMovieRecordDto,
  ): Promise<MovieRecordResponseDto> {
    return this.dataSource.transaction(async (manager) => {
      await requireMember(manager.getRepository(Member), memberId);
      const rating = await saveRating(
        manager.getRepository(Rating),
        memberId,
        dto,
      );
      // Let a favorite failure escape the callback so the earlier rating insert rolls back.
      const favorite = dto.addToFavorites
        ? await saveFavorite(
            manager.getRepository(Favorite),
            memberId,
            String(dto.movieId),
          )
        : null;

      return {
        rating: RatingResponseDto.from(rating),
        favorite: favorite ? FavoriteResponseDto.from(favorite) : null,
      };
    });
  }
}
