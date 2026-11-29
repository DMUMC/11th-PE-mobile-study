import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsDefined,
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

// POST /ratings 요청 본문 (memberId는 토큰에서 꺼내므로 받지 않는다)
export class CreateRatingDto {
  // TMDB 영화 id. movie 테이블이 없으므로 FK가 아니라 양의 정수인지만 확인한다.
  @ApiProperty({ description: 'TMDB 영화 id (양의 정수)', example: 550 })
  @IsDefined({ message: 'movieId는 필수입니다.' })
  @IsInt({ message: 'movieId는 정수여야 합니다.' })
  @Min(1, { message: 'movieId는 양의 정수여야 합니다.' })
  movieId: number;

  @ApiProperty({ description: '평점 1~5', minimum: 1, maximum: 5, example: 5 })
  @IsDefined({ message: 'score는 필수입니다.' })
  @IsInt({ message: 'score는 정수여야 합니다.' })
  @Min(1, { message: 'score는 1 이상이어야 합니다.' })
  @Max(5, { message: 'score는 5 이하여야 합니다.' })
  score: number;

  @ApiPropertyOptional({
    description: '코멘트 (500자 이하)',
    example: '최고의 영화!',
    nullable: true,
  })
  @IsOptional()
  @IsString({ message: 'comment는 문자열이어야 합니다.' })
  @MaxLength(500, { message: 'comment는 500자 이하여야 합니다.' })
  comment?: string | null;
}

// PATCH /ratings/{ratingId} 요청 본문
// 보낸 필드만 수정한다. movieId는 바꿀 수 없으므로 DTO에 없다(보내면 forbidNonWhitelisted로 400).
export class UpdateRatingDto {
  @ApiPropertyOptional({
    description: '바꿀 평점 1~5',
    minimum: 1,
    maximum: 5,
    example: 4,
  })
  @IsOptional()
  @IsInt({ message: 'score는 정수여야 합니다.' })
  @Min(1, { message: 'score는 1 이상이어야 합니다.' })
  @Max(5, { message: 'score는 5 이하여야 합니다.' })
  score?: number;

  // null을 보내면 코멘트를 지운다.
  @ApiPropertyOptional({
    description: '바꿀 코멘트 (null이면 삭제)',
    example: '다시 보니 4점',
    nullable: true,
  })
  @IsOptional()
  @IsString({ message: 'comment는 문자열이어야 합니다.' })
  @MaxLength(500, { message: 'comment는 500자 이하여야 합니다.' })
  comment?: string | null;
}
