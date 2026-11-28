import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiBody,
  ApiOperation,
  ApiParam,
  ApiTags,
} from '@nestjs/swagger';
import { ApiException } from '../api-exception.js';
import { AuthGuard, LoginMember } from '../auth.guard.js';
import { success } from '../dto/api-response.js';
import { CreateFavoriteDto } from '../dto/favorite.dto.js';
import {
  ApiFailure,
  ApiSuccess,
  favoriteInput,
  favoriteResult,
  favoriteStatus,
  movieIdSchema,
  nullResult,
} from '../openapi.js';
import { FavoriteService } from '../service/favorite.service.js';
import { SafeIdPipe } from './safe-member-id.pipe.js';

const movieIdPipe = new SafeIdPipe(
  (message) => new ApiException('COMMON400', message),
);

@ApiTags('즐겨찾기')
@ApiBearerAuth()
@ApiFailure(
  401,
  '로그인 토큰이 없거나 유효하지 않습니다.',
  'AUTH401_2',
  'AUTH401_3',
  'AUTH401_4',
)
@Controller('favorites')
@UseGuards(AuthGuard)
export class FavoriteController {
  constructor(private readonly favorites: FavoriteService) {}

  @Post()
  @ApiOperation({ summary: '즐겨찾기 등록' })
  @ApiBody({ schema: favoriteInput })
  @ApiSuccess(201, '즐겨찾기를 등록했습니다.', favoriteResult)
  @ApiFailure(400, '영화 ID를 확인해 주세요.', 'COMMON400')
  @ApiFailure(404, '해당 회원을 찾을 수 없습니다.', 'MEMBER404_1')
  @ApiFailure(409, '이미 이 영화를 즐겨찾기하셨습니다.', 'FAVORITE409_1')
  async create(
    @LoginMember() memberId: string,
    @Body() dto: CreateFavoriteDto,
  ) {
    return success(
      201,
      '즐겨찾기를 등록했습니다.',
      await this.favorites.create(memberId, dto),
    );
  }

  @Get()
  @ApiOperation({ summary: '내 즐겨찾기 조회' })
  @ApiSuccess(200, '내 즐겨찾기 목록을 조회했습니다.', {
    type: 'array',
    items: favoriteResult,
  })
  async getMyFavorites(@LoginMember() memberId: string) {
    return success(
      200,
      '내 즐겨찾기 목록을 조회했습니다.',
      await this.favorites.getMyFavorites(memberId),
    );
  }

  @Get(':movieId')
  @ApiOperation({ summary: '특정 영화의 즐겨찾기 여부 조회' })
  @ApiParam({ name: 'movieId', schema: movieIdSchema })
  @ApiSuccess(200, '즐겨찾기 여부를 조회했습니다.', favoriteStatus)
  @ApiFailure(400, '영화 ID를 확인해 주세요.', 'COMMON400')
  async getStatus(
    @LoginMember() memberId: string,
    @Param('movieId', movieIdPipe) movieId: string,
  ) {
    return success(
      200,
      '즐겨찾기 여부를 조회했습니다.',
      await this.favorites.getStatus(memberId, movieId),
    );
  }

  @Delete(':movieId')
  @ApiOperation({ summary: '즐겨찾기 해제' })
  @ApiParam({ name: 'movieId', schema: movieIdSchema })
  @ApiSuccess(200, '즐겨찾기를 해제했습니다.', nullResult)
  @ApiFailure(400, '영화 ID를 확인해 주세요.', 'COMMON400')
  @ApiFailure(404, '즐겨찾기한 영화를 찾을 수 없습니다.', 'FAVORITE404_1')
  async delete(
    @LoginMember() memberId: string,
    @Param('movieId', movieIdPipe) movieId: string,
  ) {
    await this.favorites.delete(memberId, movieId);
    return success(200, '즐겨찾기를 해제했습니다.', null);
  }
}
