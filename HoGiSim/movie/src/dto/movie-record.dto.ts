import { IsBoolean } from 'class-validator';
import type { FavoriteResponseDto } from './favorite.dto.js';
import type { RatingResponseDto } from './rating-response.dto.js';
import { CreateRatingDto } from './rating-write.dto.js';

export class CreateMovieRecordDto extends CreateRatingDto {
  @IsBoolean({ message: 'addToFavorites는 true 또는 false여야 합니다.' })
  addToFavorites: boolean;
}

export interface MovieRecordResponseDto {
  rating: RatingResponseDto;
  favorite: FavoriteResponseDto | null;
}
