import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types';
import { createTestApp } from './utils/test-app';

interface OpenApiDocument {
  components: { securitySchemes: Record<string, { scheme: string }> };
  paths: Record<
    string,
    Record<string, { security?: Record<string, string[]>[] }>
  >;
}

describe('Swagger (e2e)', () => {
  let app: INestApplication<App>;

  beforeAll(async () => {
    app = await createTestApp();
  });

  afterAll(async () => {
    await app.close();
  });

  it('토큰 없이 GET /swagger-ui-json → 200 (문서는 공개)', async () => {
    const res = await request(app.getHttpServer())
      .get('/swagger-ui-json')
      .expect(200);
    const doc = res.body as OpenApiDocument;

    // addBearerAuth(..., 'bearerAuth')로 등록한 인증 방식
    expect(doc.components.securitySchemes.bearerAuth).toMatchObject({
      scheme: 'bearer',
    });
    // 토큰이 필요한 API에는 security가 붙고, 공개 API에는 없다.
    expect(doc.paths['/favorites'].post.security).toEqual([{ bearerAuth: [] }]);
    expect(doc.paths['/ratings'].post.security).toEqual([{ bearerAuth: [] }]);
    expect(doc.paths['/members'].post.security).toBeUndefined();
    expect(doc.paths['/auth/login'].post.security).toBeUndefined();
    expect(
      doc.paths['/members/{memberId}/ratings'].get.security,
    ).toBeUndefined();
  });
});
