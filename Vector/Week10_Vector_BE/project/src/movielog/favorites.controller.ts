import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
  UsePipes,
  ValidationPipe,
} from '@nestjs/common';
import { CurrentMember, JwtGuard } from './auth';
import { FavoritesService } from './favorites.service';
import { CreateFavoriteDto, CreateMovieRecordDto } from './dto';
import { apiError } from './api-error';
@Controller(['', 'v7', 'v8'])
@UseGuards(JwtGuard)
@UsePipes(
  new ValidationPipe({
    transform: true,
    whitelist: true,
    forbidNonWhitelisted: true,
    exceptionFactory: () =>
      apiError(400, 'COMMON400', '입력값을 확인해주세요.'),
  }),
)
export class FavoritesController {
  constructor(private readonly service: FavoritesService) {}
  private query(q: Record<string, unknown>) {
    if (Object.keys(q).length)
      throw apiError(
        400,
        'COMMON400',
        '회원은 JWT에서 식별합니다. 쿼리를 받지 않습니다.',
      );
  }
  private id(id: string) {
    if (!/^[1-9]\d*$/.test(id) || Number(id) > 2147483647)
      throw apiError(400, 'COMMON400', 'movieId는 양의 정수입니다.');
    return Number(id);
  }
  @Post('favorites') create(
    @CurrentMember() member: number,
    @Body() dto: CreateFavoriteDto,
    @Query() q: Record<string, unknown>,
  ) {
    this.query(q);
    return this.service.create(member, dto.movieId);
  }
  @Get('favorites') list(
    @CurrentMember() member: number,
    @Query() q: Record<string, unknown>,
  ) {
    this.query(q);
    return this.service.list(member);
  }
  @Get('favorites/:movieId') check(
    @CurrentMember() member: number,
    @Param('movieId') id: string,
    @Query() q: Record<string, unknown>,
  ) {
    this.query(q);
    return this.service.check(member, this.id(id));
  }
  @Delete('favorites/:movieId') remove(
    @CurrentMember() member: number,
    @Param('movieId') id: string,
    @Query() q: Record<string, unknown>,
  ) {
    this.query(q);
    return this.service.remove(member, this.id(id));
  }
  @Post('movie-records') record(
    @CurrentMember() member: number,
    @Body() dto: CreateMovieRecordDto,
    @Query() q: Record<string, unknown>,
  ) {
    this.query(q);
    return this.service.record(member, dto);
  }
}
