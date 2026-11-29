import { applyDecorators, INestApplication } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiResponse,
  DocumentBuilder,
  SwaggerModule,
} from '@nestjs/swagger';
import { ErrorStatus, ErrorStatusValue } from './error-status';

// Swagger 문서 설정과, 문서에 공통 응답 { isSuccess, code, message, result } 예시를 붙이는 헬퍼.

// addBearerAuth(..., name)과 @ApiBearerAuth(name)의 name이 같아야 자물쇠가 Authorize 값과 연결된다.
export const BEARER_AUTH = 'bearerAuth';

// 9주차: 문서 UI는 /swagger-ui, 문서 JSON은 /swagger-ui-json.
// main.ts와 통합 테스트가 같은 설정을 쓰도록 함수로 분리했다.
export const SWAGGER_PATH = 'swagger-ui';

export function setupSwagger(app: INestApplication): void {
  const config = new DocumentBuilder()
    .setTitle('MovieLog API (Simba)')
    .setDescription(
      [
        '모든 응답은 { isSuccess, code, message, result } 형식입니다.',
        '자물쇠가 붙은 API는 POST /auth/login으로 받은 accessToken을 Authorize에 넣은 뒤 호출합니다.',
      ].join('\n\n'),
    )
    .setVersion('9')
    .addBearerAuth(
      {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
        description: '로그인 응답의 accessToken (Bearer 접두사 없이 입력)',
      },
      BEARER_AUTH,
    )
    .build();

  SwaggerModule.setup(
    SWAGGER_PATH,
    app,
    SwaggerModule.createDocument(app, config),
    // 새로고침해도 Authorize에 넣은 토큰을 유지한다.
    { swaggerOptions: { persistAuthorization: true } },
  );
}

// 성공 응답 예시. status 201이면 COMMON201, 나머지는 COMMON200.
export function ApiSuccess(status: 200 | 201, result: unknown) {
  const created = status === 201;
  return ApiResponse({
    status,
    description: created ? 'COMMON201' : 'COMMON200',
    content: {
      'application/json': {
        example: {
          isSuccess: true,
          code: created ? 'COMMON201' : 'COMMON200',
          message: created ? '생성되었습니다.' : '성공입니다.',
          result,
        },
      },
    },
  });
}

// 실패 응답 예시. 같은 HTTP 상태의 code가 여러 개면 하나의 응답 아래 examples로 나열한다.
// 예) 409 → FAVORITE409_1, RATING409_1
export function ApiFailure(...errors: ErrorStatusValue[]) {
  const byStatus = new Map<number, ErrorStatusValue[]>();
  for (const error of errors) {
    byStatus.set(error.status, [...(byStatus.get(error.status) ?? []), error]);
  }
  return applyDecorators(
    ...[...byStatus].map(([status, list]) =>
      ApiResponse({
        status,
        description: list.map((error) => error.code).join(', '),
        content: {
          'application/json': {
            examples: Object.fromEntries(
              list.map((error) => [
                error.code,
                {
                  summary: error.message,
                  value: {
                    isSuccess: false,
                    code: error.code,
                    message: error.message,
                    result: null,
                  },
                },
              ]),
            ),
          },
        },
      }),
    ),
  );
}

// ValidationPipe가 보내는 400 예시. result에 어떤 필드가 왜 틀렸는지 담긴다.
export function ApiValidationFailure(...messages: string[]) {
  return ApiResponse({
    status: 400,
    description: 'COMMON400',
    content: {
      'application/json': {
        example: {
          isSuccess: false,
          code: ErrorStatus.BAD_REQUEST.code,
          message: ErrorStatus.BAD_REQUEST.message,
          result: messages,
        },
      },
    },
  });
}

// 인증이 필요한 API: Swagger UI의 자물쇠 표시 + 401 예시 3종.
export function ApiAuth() {
  return applyDecorators(
    ApiBearerAuth(BEARER_AUTH),
    ApiFailure(
      ErrorStatus.AUTH_TOKEN_MISSING,
      ErrorStatus.AUTH_TOKEN_INVALID,
      ErrorStatus.AUTH_TOKEN_EXPIRED,
    ),
  );
}
