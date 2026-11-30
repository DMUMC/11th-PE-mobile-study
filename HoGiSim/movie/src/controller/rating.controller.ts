import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiBody,
  ApiOperation,
  ApiParam,
  ApiQuery,
  ApiResponse,
  ApiTags,
} from '@nestjs/swagger';
import {
  ApiFailure,
  ApiQueryValidationFailure,
  ApiSessionErrors,
  ApiSuccess,
  idSchema,
  nullResult,
  ratingInput,
  ratingResult,
  ratingUpdateInput,
} from '../openapi.js';
import { AuthGuard, LoginMember } from '../auth.guard.js';
import { RatingService } from '../service/rating.service.js';
import { CreateRatingDto, UpdateRatingDto } from '../dto/rating-write.dto.js';
import { success } from '../dto/api-response.js';
import { SafeIdPipe } from './safe-member-id.pipe.js';
import { RatingsQueryDto } from '../dto/ratings-query.dto.js';
import type { RatingResponseDto } from '../dto/rating-response.dto.js';

@ApiTags('평점')
@Controller()
export class RatingController {
  constructor(private readonly ratingService: RatingService) {}

  @Post('ratings')
  @ApiOperation({ summary: '로그인한 회원의 영화 평점 등록' })
  @ApiBody({ schema: ratingInput })
  @ApiSuccess(201, '평점을 등록했습니다.', ratingResult)
  @ApiFailure(400, '평점 입력을 확인해 주세요.', 'COMMON400')
  @ApiSessionErrors()
  @ApiFailure(404, '해당 회원을 찾을 수 없습니다.', 'MEMBER404_1')
  @ApiFailure(409, '이미 이 영화에 평점을 남기셨습니다.', 'RATING409_1')
  @ApiBearerAuth()
  @UseGuards(AuthGuard)
  async create(@LoginMember() memberId: string, @Body() dto: CreateRatingDto) {
    const result = await this.ratingService.create(memberId, dto);
    return success(201, '평점을 등록했습니다.', result);
  }

  @Patch('ratings/:ratingId')
  @ApiOperation({ summary: '본인이 등록한 평점 수정' })
  @ApiParam({ name: 'ratingId', schema: idSchema })
  @ApiBody({ schema: ratingUpdateInput })
  @ApiSuccess(200, '평점을 수정했습니다.', ratingResult)
  @ApiFailure(400, '평점 ID와 입력을 확인해 주세요.', 'COMMON400')
  @ApiSessionErrors()
  @ApiFailure(403, '다른 회원의 평점은 수정할 수 없습니다.', 'RATING403_1')
  @ApiFailure(404, '해당 평점을 찾을 수 없습니다.', 'RATING404_1')
  @ApiBearerAuth()
  @UseGuards(AuthGuard)
  async update(
    @LoginMember() memberId: string,
    @Param('ratingId', SafeIdPipe) ratingId: string,
    @Body() dto: UpdateRatingDto,
  ) {
    const result = await this.ratingService.update(memberId, ratingId, dto);
    return success(200, '평점을 수정했습니다.', result);
  }

  @Delete('ratings/:ratingId')
  @ApiOperation({ summary: '본인이 등록한 평점 삭제' })
  @ApiParam({ name: 'ratingId', schema: idSchema })
  @ApiSuccess(200, '평점을 삭제했습니다.', nullResult)
  @ApiFailure(400, '평점 ID를 확인해 주세요.', 'COMMON400')
  @ApiSessionErrors()
  @ApiFailure(403, '다른 회원의 평점은 삭제할 수 없습니다.', 'RATING403_1')
  @ApiFailure(404, '해당 평점을 찾을 수 없습니다.', 'RATING404_1')
  @ApiBearerAuth()
  @UseGuards(AuthGuard)
  @HttpCode(HttpStatus.OK)
  async delete(
    @LoginMember() memberId: string,
    @Param('ratingId', SafeIdPipe) ratingId: string,
  ) {
    await this.ratingService.delete(memberId, ratingId);
    return success(200, '평점을 삭제했습니다.', null);
  }

  @Get('members/:memberId/ratings')
  @ApiOperation({
    summary: '회원별 평점을 최신 등록순으로 조회',
    description:
      '공개 API입니다. page와 size가 모두 없으면 전체 목록을 반환합니다.',
  })
  @ApiParam({ name: 'memberId', schema: idSchema })
  @ApiQuery({
    name: 'page',
    required: false,
    schema: { type: 'integer', minimum: 0, maximum: 100000, example: 0 },
  })
  @ApiQuery({
    name: 'size',
    required: false,
    schema: { type: 'integer', minimum: 1, maximum: 100, example: 10 },
  })
  @ApiResponse({
    status: 200,
    description: '회원별 평점 배열',
    schema: { type: 'array', items: ratingResult },
  })
  @ApiQueryValidationFailure()
  @ApiFailure(404, '해당 회원을 찾을 수 없습니다.', 'MEMBER404_1')
  getRatings(
    @Param('memberId', SafeIdPipe) memberId: string,
    @Query() query: RatingsQueryDto,
  ): Promise<RatingResponseDto[]> {
    return this.ratingService.getRatingsByMember(memberId, query);
  }
}
