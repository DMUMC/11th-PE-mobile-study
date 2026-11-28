import type { INestApplication } from '@nestjs/common';
import { ApiResponse, DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import type { ApiResponseSchemaHost } from '@nestjs/swagger';

type Schema = ApiResponseSchemaHost['schema'];

export const idSchema: Schema = {
  type: 'integer',
  minimum: 1,
  maximum: Number.MAX_SAFE_INTEGER,
};
export const movieIdSchema: Schema = {
  ...idSchema,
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
const email: Schema = {
  type: 'string',
  format: 'email',
  maxLength: 254,
  example: 'movie@example.com',
};
const nickname: Schema = {
  type: 'string',
  minLength: 2,
  maxLength: 12,
  example: '영화팬',
};
const password: Schema = {
  type: 'string',
  format: 'password',
  writeOnly: true,
  example: 'Example!123',
};

function input(
  properties: NonNullable<Schema['properties']>,
  required: string[],
): Schema {
  return { type: 'object', properties, required, additionalProperties: false };
}

export const signupInput = input(
  {
    email,
    nickname,
    password: {
      ...password,
      minLength: 8,
      description:
        '대문자, 소문자, 숫자, 특수문자를 포함합니다. UTF-8 기준 72바이트 이하여야 합니다.',
    },
  },
  ['email', 'nickname', 'password'],
);
export const loginInput = input(
  { email, password: { ...password, minLength: 1 } },
  ['email', 'password'],
);
export const nicknameInput = input({ nickname }, ['nickname']);
export const signupResult = input(
  { memberId: { ...idSchema, example: 1 }, email, nickname },
  ['memberId', 'email', 'nickname'],
);
export const memberInfoResult = input({ email, nickname, createdAt: date }, [
  'email',
  'nickname',
  'createdAt',
]);
export const loginResult = input(
  {
    nickname,
    accessToken: {
      type: 'string',
      description: '로그인 시 발급되는 JWT입니다.',
      example: '<accessToken>',
    },
  },
  ['nickname', 'accessToken'],
);
export const availabilityResult = input(
  { available: { type: 'boolean', example: true } },
  ['available'],
);
export const ratingInput = input({ movieId: movieIdSchema, score, comment }, [
  'movieId',
  'score',
]);
export const ratingUpdateInput = input({ score, comment }, ['score']);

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
    favoriteId: { ...idSchema, example: 7 },
    movieId: movieIdSchema,
    createdAt: date,
  },
};
export const favoriteStatus: Schema = {
  type: 'object',
  required: ['isFavorite'],
  properties: { isFavorite: { type: 'boolean', example: false } },
};
export const ratingResult: Schema = {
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
    ratingId: { ...idSchema, example: 3 },
    movieId: movieIdSchema,
    score,
    comment,
    createdAt: date,
    updatedAt: date,
  },
};
export const recordResult: Schema = {
  type: 'object',
  required: ['rating', 'favorite'],
  properties: {
    rating: ratingResult,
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

export function ApiSessionErrors() {
  return ApiFailure(
    401,
    '로그인 토큰이 없거나 유효하지 않습니다.',
    'AUTH401_2',
    'AUTH401_3',
    'AUTH401_4',
  );
}

export function ApiQueryValidationFailure() {
  return ApiResponse({
    status: 400,
    description: '요청 경로 또는 쿼리 검증 오류',
    schema: {
      type: 'object',
      required: ['statusCode', 'message', 'error'],
      properties: {
        statusCode: { type: 'integer', example: 400 },
        message: {
          oneOf: [
            { type: 'string' },
            { type: 'array', items: { type: 'string' } },
          ],
          example: ['요청 값을 확인해 주세요.'],
        },
        error: { type: 'string', example: 'Bad Request' },
      },
    },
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
      '자물쇠가 붙은 API는 Bearer JWT가 필요합니다. 로그인, 회원가입, 회원별 평점과 중복 조회는 공개 API입니다.',
    )
    .setVersion('9')
    .addBearerAuth()
    .build();
  const document = () => SwaggerModule.createDocument(app, config);
  SwaggerModule.setup('swagger-ui', app, document, {
    swaggerOptions: { deepLinking: true, persistAuthorization: false },
  });
  SwaggerModule.setup('docs', app, document, {
    swaggerOptions: { deepLinking: true, persistAuthorization: false },
  });
}
