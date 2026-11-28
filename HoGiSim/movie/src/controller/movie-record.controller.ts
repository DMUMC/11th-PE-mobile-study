import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiBody, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AuthGuard, LoginMember } from '../auth.guard.js';
import { success } from '../dto/api-response.js';
import { CreateMovieRecordDto } from '../dto/movie-record.dto.js';
import {
  ApiFailure,
  ApiSuccess,
  recordInput,
  recordResult,
} from '../openapi.js';
import { MovieRecordService } from '../service/movie-record.service.js';

@ApiTags('영화 기록')
@ApiBearerAuth()
@Controller('movie-records')
@UseGuards(AuthGuard)
export class MovieRecordController {
  constructor(private readonly movieRecords: MovieRecordService) {}

  @Post()
  @ApiOperation({
    summary: '평점과 선택한 즐겨찾기를 한 트랜잭션에서 저장',
    description:
      'addToFavorites가 false이면 평점만 저장합니다. 즐겨찾기 저장이 실패하면 같은 요청의 평점도 롤백합니다.',
  })
  @ApiBody({ schema: recordInput })
  @ApiSuccess(201, '영화 기록을 저장했습니다.', recordResult)
  @ApiFailure(400, '영화 기록 입력을 확인해 주세요.', 'COMMON400')
  @ApiFailure(
    401,
    '로그인 토큰이 없거나 유효하지 않습니다.',
    'AUTH401_2',
    'AUTH401_3',
    'AUTH401_4',
  )
  @ApiFailure(404, '해당 회원을 찾을 수 없습니다.', 'MEMBER404_1')
  @ApiFailure(
    409,
    '이미 등록된 평점 또는 즐겨찾기가 있습니다.',
    'RATING409_1',
    'FAVORITE409_1',
  )
  async create(
    @LoginMember() memberId: string,
    @Body() dto: CreateMovieRecordDto,
  ) {
    return success(
      201,
      '영화 기록을 저장했습니다.',
      await this.movieRecords.create(memberId, dto),
    );
  }
}
