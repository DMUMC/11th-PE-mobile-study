import type { Favorite } from '../entity/favorite.entity.js';
import { toApiId } from './api-id.js';
import { MovieIdDto } from './movie-id.dto.js';

export class CreateFavoriteDto extends MovieIdDto {}

export class FavoriteResponseDto {
  favoriteId: number;
  movieId: number;
  createdAt: string;

  static from(favorite: Favorite): FavoriteResponseDto {
    return {
      favoriteId: toApiId(favorite.favoriteId),
      movieId: toApiId(favorite.movieId),
      createdAt: favorite.createdAt.toISOString(),
    };
  }
}

export interface FavoriteStatusResponseDto {
  isFavorite: boolean;
}
