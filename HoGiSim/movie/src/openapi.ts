import type { INestApplication } from '@nestjs/common';
import { ApiResponse, DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import type { ApiResponseSchemaHost } from '@nestjs/swagger';

type Schema = ApiResponseSchemaHost['schema'];

const id: Schema = {
  type: 'integer',
  minimum: 1,
  maximum: Number.MAX_SAFE_INTEGER,
};
export const movieIdSchema: Schema = {
  ...id,
  example: 550,
  description: 'TMDB 영화 ID',
};
const score: Schema = { type: 'integer', minimum: 1, maximum: 5, example: 5 };
const comment: Schema = {
  type: 'string',
  nullable: true,
  maxLength: 500,
  example: '다시 보고 싶은 영화',
};
const date: Schema = {
  type: 'string',
  format: 'date-time',
  example: '2026-09-06T12:00:00.000Z',
};

export const favoriteInput: Schema = {
  type: 'object',
  required: ['movieId'],
  additionalProperties: false,
  properties: { movieId: movieIdSchema },
};
export const recordInput: Schema = {
  type: 'object',
  required: ['movieId', 'score', 'addToFavorites'],
  additionalProperties: false,
  properties: {
    movieId: movieIdSchema,
    score,
    comment,
    addToFavorites: { type: 'boolean', example: true },
  },
};
export const favoriteResult: Schema = {
  type: 'object',
  required: ['favoriteId', 'movieId', 'createdAt'],
  properties: {
    favoriteId: { ...id, example: 7 },
    movieId: movieIdSchema,
    createdAt: date,
  },
};
export const favoriteStatus: Schema = {
  type: 'object',
  required: ['isFavorite'],
  properties: { isFavorite: { type: 'boolean', example: false } },
};
export const recordResult: Schema = {
  type: 'object',
  required: ['rating', 'favorite'],
  properties: {
    rating: {
      type: 'object',
      required: [
        'ratingId',
        'movieId',
        'score',
        'comment',
        'createdAt',
        'updatedAt',
      ],
      properties: {
        ratingId: { ...id, example: 3 },
        movieId: movieIdSchema,
        score,
        comment,
        createdAt: date,
        updatedAt: date,
      },
    },
    favorite: { ...favoriteResult, nullable: true },
  },
};
export const nullResult: Schema = {
  type: 'object',
  nullable: true,
  enum: [null],
  example: null,
};

export function ApiSuccess(status: 200 | 201, message: string, result: Schema) {
  return ApiResponse({
    status,
    description: message,
    schema: responseSchema(true, [`COMMON${status}`], message, result),
  });
}

export function ApiFailure(
  status: number,
  message: string,
  ...codes: string[]
) {
  return ApiResponse({
    status,
    description: `${message} (${codes.join(', ')})`,
    schema: responseSchema(false, codes, message, nullResult),
  });
}

function responseSchema(
  isSuccess: boolean,
  codes: string[],
  message: string,
  result: Schema,
): Schema {
  return {
    type: 'object',
    required: ['isSuccess', 'code', 'message', 'result'],
    properties: {
      isSuccess: { type: 'boolean', example: isSuccess },
      code: { type: 'string', enum: codes, example: codes[0] },
      message: { type: 'string', example: message },
      result,
    },
  };
}

export function setupOpenApi(app: INestApplication): void {
  const config = new DocumentBuilder()
    .setTitle('MovieLog API')
    .setDescription(
      '즐겨찾기와 영화 기록은 Bearer JWT가 필요합니다. 로그인, 회원가입, 공개 조회에는 인증 헤더가 필요하지 않습니다.',
    )
    .setVersion('8')
    .addBearerAuth()
    .build();
  SwaggerModule.setup(
    'docs',
    app,
    () => SwaggerModule.createDocument(app, config),
    {
      swaggerOptions: { deepLinking: true },
    },
  );
}
