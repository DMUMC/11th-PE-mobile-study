import { IsInt, Max, Min } from 'class-validator';

export class MovieIdDto {
  @IsInt({ message: 'movieId는 양의 안전 정수여야 합니다.' })
  @Min(1, { message: 'movieId는 양의 안전 정수여야 합니다.' })
  @Max(Number.MAX_SAFE_INTEGER, {
    message: 'movieId는 양의 안전 정수여야 합니다.',
  })
  movieId: number;
}
