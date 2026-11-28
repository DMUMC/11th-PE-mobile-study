import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { ApiException } from '../api-exception.js';
import { FavoriteResponseDto } from '../dto/favorite.dto.js';
import type {
  CreateFavoriteDto,
  FavoriteStatusResponseDto,
} from '../dto/favorite.dto.js';
import { Favorite } from '../entity/favorite.entity.js';
import { Member } from '../entity/member.entity.js';
import { requireMember, saveFavorite } from '../repository/movie-writes.js';

@Injectable()
export class FavoriteService {
  constructor(
    @InjectRepository(Favorite)
    private readonly favorites: Repository<Favorite>,
    @InjectRepository(Member) private readonly members: Repository<Member>,
  ) {}

  async create(
    memberId: string,
    dto: CreateFavoriteDto,
  ): Promise<FavoriteResponseDto> {
    await requireMember(this.members, memberId);
    const favorite = await saveFavorite(
      this.favorites,
      memberId,
      String(dto.movieId),
    );
    return FavoriteResponseDto.from(favorite);
  }

  async getMyFavorites(memberId: string): Promise<FavoriteResponseDto[]> {
    const rows = await this.favorites.find({
      where: { member: { memberId } },
      order: { favoriteId: 'DESC' },
    });
    return rows.map((favorite) => FavoriteResponseDto.from(favorite));
  }

  async getStatus(
    memberId: string,
    movieId: string,
  ): Promise<FavoriteStatusResponseDto> {
    return {
      isFavorite: await this.favorites.existsBy({
        member: { memberId },
        movieId,
      }),
    };
  }

  async delete(memberId: string, movieId: string): Promise<void> {
    const result = await this.favorites.delete({
      member: { memberId },
      movieId,
    });
    if (result.affected === 0) throw new ApiException('FAVORITE404_1');
  }
}
