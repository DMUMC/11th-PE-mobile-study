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
import { ApiBearerAuth } from '@nestjs/swagger';
import { AuthGuard, LoginMember } from '../auth.guard.js';
import { RatingService } from '../service/rating.service.js';
import { CreateRatingDto, UpdateRatingDto } from '../dto/rating-write.dto.js';
import { success } from '../dto/api-response.js';
import { SafeIdPipe } from './safe-member-id.pipe.js';
import { RatingsQueryDto } from '../dto/ratings-query.dto.js';
import type { RatingResponseDto } from '../dto/rating-response.dto.js';

@Controller()
export class RatingController {
  constructor(private readonly ratingService: RatingService) {}

  @Post('ratings')
  @ApiBearerAuth()
  @UseGuards(AuthGuard)
  async create(@LoginMember() memberId: string, @Body() dto: CreateRatingDto) {
    const result = await this.ratingService.create(memberId, dto);
    return success(201, '평점을 등록했습니다.', result);
  }

  @Patch('ratings/:ratingId')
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
  getRatings(
    @Param('memberId', SafeIdPipe) memberId: string,
    @Query() query: RatingsQueryDto,
  ): Promise<RatingResponseDto[]> {
    return this.ratingService.getRatingsByMember(memberId, query);
  }
}
