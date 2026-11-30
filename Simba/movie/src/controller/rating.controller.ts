import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiOperation, ApiParam, ApiTags } from '@nestjs/swagger';
import { ErrorStatus } from '../common/error-status';
import {
  ApiAuth,
  ApiFailure,
  ApiSuccess,
  ApiValidationFailure,
} from '../common/swagger';
import { LoginMember } from '../decorator/login-member.decorator';
import { CreateRatingDto, UpdateRatingDto } from '../dto/rating-request.dto';
import { RatingResponseDto } from '../dto/rating-response.dto';
import { AuthGuard } from '../guard/auth.guard';
import { RatingService } from '../service/rating.service';

const RATING_EXAMPLE = {
  ratingId: 12,
  movieId: 550,
  score: 5,
  comment: '최고의 영화!',
  createdAt: '2026-11-29T12:00:00.000Z',
  updatedAt: '2026-11-29T12:00:00.000Z',
};

// 7주차: 쓰기 API는 "누가"를 URL이 아니라 토큰에서 꺼낸다.
// 조회(members/:memberId/ratings)와 쓰기(ratings/...)의 경로 앞부분이 달라서
// @Controller()에 접두사를 두지 않고 메서드마다 전체 경로를 적는다.
// 경로 id가 숫자가 아니면 ParseIntPipe가 400으로 응답한다.
// 9주차: 공개 조회와 토큰이 필요한 쓰기가 섞여 있으므로 @ApiAuth()는 메서드마다 붙인다.
@ApiTags('Rating')
@Controller()
export class RatingController {
  constructor(private readonly ratingService: RatingService) {}

  // GET /members/{memberId}/ratings — 공개 조회 (토큰 불필요)
  @Get('members/:memberId/ratings')
  @ApiOperation({ summary: '유저별 평점 목록 조회 (최신순, 공개)' })
  @ApiParam({ name: 'memberId', description: '회원 id', example: 1 })
  @ApiSuccess(200, [RATING_EXAMPLE])
  @ApiValidationFailure('Validation failed (numeric string is expected)')
  @ApiFailure(ErrorStatus.MEMBER_NOT_FOUND)
  getMemberRatings(
    @Param('memberId', ParseIntPipe) memberId: number,
  ): Promise<RatingResponseDto[]> {
    return this.ratingService.getRatingsByMember(memberId);
  }

  // POST /ratings — 내 평점 등록
  @Post('ratings')
  @HttpCode(201)
  @UseGuards(AuthGuard)
  @ApiAuth()
  @ApiOperation({ summary: '평점 등록' })
  @ApiSuccess(201, RATING_EXAMPLE)
  @ApiValidationFailure('score는 5 이하여야 합니다.')
  @ApiFailure(ErrorStatus.MEMBER_NOT_FOUND, ErrorStatus.RATING_DUPLICATED)
  createRating(
    @LoginMember() memberId: number,
    @Body() dto: CreateRatingDto,
  ): Promise<RatingResponseDto> {
    return this.ratingService.createRating(memberId, dto);
  }

  // PATCH /ratings/{ratingId} — 내 평점 수정
  @Patch('ratings/:ratingId')
  @UseGuards(AuthGuard)
  @ApiAuth()
  @ApiOperation({ summary: '평점 수정 (보낸 필드만 수정, 본인 평점만)' })
  @ApiParam({ name: 'ratingId', description: '평점 id', example: 12 })
  @ApiSuccess(200, { ...RATING_EXAMPLE, score: 4 })
  @ApiValidationFailure('property movieId should not exist')
  @ApiFailure(ErrorStatus.RATING_FORBIDDEN, ErrorStatus.RATING_NOT_FOUND)
  updateRating(
    @LoginMember() memberId: number,
    @Param('ratingId', ParseIntPipe) ratingId: number,
    @Body() dto: UpdateRatingDto,
  ): Promise<RatingResponseDto> {
    return this.ratingService.updateRating(memberId, ratingId, dto);
  }

  // DELETE /ratings/{ratingId} — 내 평점 삭제.
  // 공통 응답 { isSuccess, code, message, result: null }을 보내야 하므로 204가 아니라 200.
  @Delete('ratings/:ratingId')
  @HttpCode(200)
  @UseGuards(AuthGuard)
  @ApiAuth()
  @ApiOperation({ summary: '평점 삭제 (본인 평점만)' })
  @ApiParam({ name: 'ratingId', description: '평점 id', example: 12 })
  @ApiSuccess(200, null)
  @ApiFailure(ErrorStatus.RATING_FORBIDDEN, ErrorStatus.RATING_NOT_FOUND)
  async deleteRating(
    @LoginMember() memberId: number,
    @Param('ratingId', ParseIntPipe) ratingId: number,
  ): Promise<null> {
    await this.ratingService.deleteRating(memberId, ratingId);
    return null;
  }
}
