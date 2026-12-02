type Schema = Record<string, unknown>;
const ref = (name: string) => ({ $ref: '#/components/schemas/' + name });
const err = (status: number, code: string) => ({
  description: `HTTP ${status} / ${code}`,
  content: {
    'application/json': {
      example: {
        statusCode: status,
        code,
        message: '요청을 처리하지 못했습니다.',
      },
      schema: ref('Error'),
    },
  },
});
const schemas: Record<string, Schema> = {
  Error: {
    type: 'object',
    properties: {
      statusCode: { type: 'integer' },
      code: { type: 'string' },
      message: { type: 'string' },
    },
  },
  FavoriteRequest: {
    type: 'object',
    additionalProperties: false,
    required: ['movieId'],
    properties: { movieId: { type: 'integer', minimum: 1, example: 550 } },
  },
  RatingRequest: {
    type: 'object',
    additionalProperties: false,
    required: ['movieId', 'score'],
    properties: {
      movieId: { type: 'integer', minimum: 1, example: 550 },
      score: { type: 'integer', minimum: 1, maximum: 5, example: 5 },
      comment: { type: 'string', maxLength: 500 },
    },
  },
  RatingUpdate: {
    type: 'object',
    additionalProperties: false,
    required: ['score'],
    properties: {
      score: { type: 'integer', minimum: 1, maximum: 5, example: 4 },
      comment: { type: 'string', maxLength: 500 },
    },
  },
  MovieRecord: {
    type: 'object',
    additionalProperties: false,
    required: ['movieId', 'score', 'addToFavorites'],
    properties: {
      movieId: { type: 'integer', minimum: 1, example: 157336 },
      score: { type: 'integer', minimum: 1, maximum: 5, example: 5 },
      comment: { type: 'string', maxLength: 500 },
      addToFavorites: { type: 'boolean', example: true },
    },
  },
  Login: {
    type: 'object',
    required: ['email', 'password'],
    properties: {
      email: { type: 'string', format: 'email' },
      password: { type: 'string', format: 'password', writeOnly: true },
    },
  },
  Signup: {
    type: 'object',
    required: ['email', 'password', 'nickname'],
    properties: {
      email: { type: 'string', format: 'email' },
      password: { type: 'string', format: 'password', writeOnly: true },
      nickname: { type: 'string', minLength: 2, maxLength: 24 },
    },
  },
  Nickname: {
    type: 'object',
    required: ['nickname'],
    properties: {
      nickname: {
        type: 'string',
        minLength: 2,
        maxLength: 12,
        example: 'Vector',
      },
    },
  },
};
const paths: Record<string, Record<string, unknown>> = {};
function op(
  path: string,
  method: string,
  summary: string,
  token: boolean,
  tag: string,
  status: number,
  request?: string,
  errors: Record<number, string> = {},
) {
  const parameters = [...path.matchAll(/\{([^}]+)\}/g)].map((m) => ({
    name: m[1],
    in: 'path',
    required: true,
    schema: { type: 'integer', minimum: 1 },
  }));
  const responses: Record<string, unknown> = {
    [status]: { description: '성공 응답 (객체 또는 배열)' },
    400: err(400, 'COMMON400'),
  };
  if (token)
    responses['401'] = err(
      401,
      'AUTH401_1 / AUTH401_2 / AUTH401_3 / AUTH401_4',
    );
  for (const [code, value] of Object.entries(errors))
    responses[code] = err(Number(code), value);
  (paths[path] ??= {})[method] = {
    summary,
    description:
      summary +
      ' · 토큰 ' +
      (token ? '필요. 회원은 JWT로 식별합니다.' : '불필요.'),
    tags: [tag],
    security: token ? [{ bearerAuth: [] }] : [],
    parameters,
    responses,
    ...(request
      ? {
          requestBody: {
            required: true,
            content: { 'application/json': { schema: ref(request) } },
          },
        }
      : {}),
  };
}
op(
  '/auth/login',
  'post',
  '이메일·비밀번호 로그인',
  false,
  'Auth',
  200,
  'Login',
  { 401: 'AUTH401_1' },
);
op('/members', 'post', '회원가입', false, 'Auth', 201, 'Signup', {
  409: 'DUPLICATE_MEMBER',
});
op('/members/me', 'get', '내 정보 조회', true, 'Members', 200);
op('/members/me', 'patch', '내 닉네임 수정', true, 'Members', 200, 'Nickname', {
  409: 'MEMBER409_1',
  404: 'MEMBER404_1',
});
op(
  '/members/{memberId}/ratings',
  'get',
  '회원별 평점 목록 조회',
  false,
  'Ratings',
  200,
);
op('/ratings', 'post', '평점 등록', true, 'Ratings', 201, 'RatingRequest', {
  409: 'RATING409_1',
  404: 'MEMBER404_1',
});
op(
  '/ratings/{id}',
  'patch',
  '본인 평점 수정',
  true,
  'Ratings',
  200,
  'RatingUpdate',
  { 403: 'RATING403_1', 404: 'RATING404_1' },
);
op(
  '/ratings/{id}',
  'delete',
  '본인 평점 삭제',
  true,
  'Ratings',
  204,
  undefined,
  { 403: 'RATING403_1', 404: 'RATING404_1' },
);
op(
  '/favorites',
  'post',
  '즐겨찾기 등록',
  true,
  'Favorites',
  201,
  'FavoriteRequest',
  { 409: 'FAVORITE409_1', 404: 'MEMBER404_1' },
);
op('/favorites', 'get', '내 즐겨찾기 목록', true, 'Favorites', 200);
op(
  '/favorites/{movieId}',
  'get',
  '내 즐겨찾기 여부 조회',
  true,
  'Favorites',
  200,
);
op(
  '/favorites/{movieId}',
  'delete',
  '내 즐겨찾기 해제',
  true,
  'Favorites',
  200,
  undefined,
  { 404: 'FAVORITE404_1' },
);
op(
  '/movie-records',
  'post',
  '평점·즐겨찾기를 같은 트랜잭션으로 저장',
  true,
  'Movie records',
  201,
  'MovieRecord',
  { 409: 'RATING409_1 / FAVORITE409_1' },
);
for (const field of ['email', 'nickname']) {
  op(
    '/members/check-' + field,
    'get',
    field + ' 사용 가능 여부',
    false,
    'Members',
    200,
  );
  (
    paths['/members/check-' + field].get as { parameters: unknown[] }
  ).parameters = [
    { name: field, in: 'query', required: true, schema: { type: 'string' } },
  ];
}
export const openApiDocument = {
  openapi: '3.0.3',
  info: {
    title: 'MovieLog · Workbook Restored',
    version: '9.0.0',
    description:
      '8·9주차 재구성. JWT Bearer 인증, 평점·회원·즐겨찾기 API. /v7와 /v8 prefix 별칭도 지원합니다. 성공은 객체/배열, 실패는 HTTP 상태와 code를 반환합니다.',
  },
  paths,
  components: {
    securitySchemes: {
      bearerAuth: { type: 'http', scheme: 'bearer', bearerFormat: 'JWT' },
    },
    schemas,
  },
};
