import { INestApplication, ValidationPipe } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { Test } from '@nestjs/testing';
import { TypeOrmModule } from '@nestjs/typeorm';
import request from 'supertest';
import { App } from 'supertest/types';
import { getMetadataArgsStorage } from 'typeorm';
import { CONTROLLERS, ENTITIES, PROVIDERS } from '../../src/app.components';
import { HttpExceptionFilter } from '../../src/common/http-exception.filter';
import { ResponseInterceptor } from '../../src/common/response.interceptor';
import { setupSwagger } from '../../src/common/swagger';

// [sqljs 호환 우회] 엔티티의 PK는 @PrimaryGeneratedColumn({ type: 'bigint' })(MySQL BIGINT AUTO_INCREMENT)다.
// SQLite는 AUTOINCREMENT를 "INTEGER PRIMARY KEY"에만 허용해서, 그대로 synchronize 하면
//   QueryFailedError: AUTOINCREMENT is only allowed on an INTEGER PRIMARY KEY
// 로 테이블 생성이 실패한다. 운영 엔티티는 그대로 두고, 테스트에서만 PK 컬럼 메타데이터를 integer로 바꾼다.
// (SQLite의 INTEGER는 8바이트라 BIGINT 범위를 그대로 담는다.)
// 그 밖의 타입(movie_id bigint, score tinyint, comment text, created_at datetime)은 SQLite가 받아 준다.
function useSqliteCompatiblePrimaryKeys(): void {
  for (const column of getMetadataArgsStorage().columns) {
    if (column.options.primary && column.options.type === 'bigint') {
      column.options.type = 'integer';
    }
  }
}

// 9주차 통합 테스트용 앱.
// AppModule은 MySQL(.env)에 연결하므로 그대로 쓰지 않고, 같은 컨트롤러·서비스·엔티티를
// 메모리 DB(sqljs)와 테스트용 JWT 비밀키로 다시 조립한다. → 로컬 MySQL 없이 실행된다.
export async function createTestApp(): Promise<INestApplication<App>> {
  useSqliteCompatiblePrimaryKeys();

  const moduleRef = await Test.createTestingModule({
    imports: [
      TypeOrmModule.forRoot({
        type: 'sqljs', // 파일 없이 메모리에만 존재하는 SQLite (sql.js = WebAssembly SQLite)
        autoLoadEntities: true,
        synchronize: true, // 테스트 DB는 매번 비어 있으므로 엔티티로 테이블을 만든다.
        dropSchema: true,
        logging: false,
      }),
      TypeOrmModule.forFeature(ENTITIES),
      JwtModule.register({
        global: true,
        secret: 'e2e-test-secret-must-be-at-least-32-chars',
        signOptions: { expiresIn: 3600 },
      }),
    ],
    controllers: CONTROLLERS,
    providers: PROVIDERS,
  }).compile();

  const app = moduleRef.createNestApplication<INestApplication<App>>();

  // main.ts의 bootstrap()은 테스트에서 실행되지 않는다.
  // 전역 Pipe·Interceptor·Filter를 다시 붙이지 않으면 400/401 응답 모양이 실제 서버와 달라진다.
  app.useGlobalPipes(
    new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true }),
  );
  app.useGlobalInterceptors(new ResponseInterceptor());
  app.useGlobalFilters(new HttpExceptionFilter());
  setupSwagger(app);

  await app.init();
  return app;
}

interface ApiBody<T> {
  isSuccess: boolean;
  code: string;
  message: string;
  result: T;
}

export interface TestMember {
  memberId: number;
  accessToken: string;
}

// 회원가입 → 로그인으로 실제 토큰을 받는다. suffix로 테스트마다 다른 회원을 만든다.
export async function signUpAndLogin(
  app: INestApplication<App>,
  suffix: string,
): Promise<TestMember> {
  const email = `e2e-${suffix}@umc.com`;
  const password = 'Simba1234!';

  const signUp = await request(app.getHttpServer())
    .post('/members')
    .send({ email, nickname: `테스트${suffix}`, password })
    .expect(201);
  const { memberId } = (signUp.body as ApiBody<{ memberId: number }>).result;

  const login = await request(app.getHttpServer())
    .post('/auth/login')
    .send({ email, password })
    .expect(200);
  const { accessToken } = (login.body as ApiBody<{ accessToken: string }>)
    .result;

  return { memberId, accessToken };
}
