import { Favorite } from './favorite.entity';
import { FavoritesService } from './favorites.service';
import { FavoritesController } from './favorites.controller';
import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AccessTokens, JwtGuard } from './auth';
import { Member } from './member.entity';
import { MembersService } from './members.service';
import { MovieLogController } from './movielog.controller';
import { Rating } from './rating.entity';
import { RatingsService } from './ratings.service';

@Module({
  imports: [TypeOrmModule.forFeature([Member, Rating, Favorite])],
  controllers: [MovieLogController, FavoritesController],
  providers: [
    MembersService,
    RatingsService,
    AccessTokens,
    JwtGuard,
    FavoritesService,
  ],
})
export class MovieLogModule {}
