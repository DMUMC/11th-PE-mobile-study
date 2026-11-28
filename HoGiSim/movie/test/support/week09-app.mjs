import 'reflect-metadata';
import { randomBytes } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { Module } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import { TypeOrmModule } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';
import { AuthGuard } from '../../dist/auth.guard.js';
import { AuthController } from '../../dist/controller/auth.controller.js';
import { FavoriteController } from '../../dist/controller/favorite.controller.js';
import { MemberController } from '../../dist/controller/member.controller.js';
import { MovieRecordController } from '../../dist/controller/movie-record.controller.js';
import { RatingController } from '../../dist/controller/rating.controller.js';
import { Favorite } from '../../dist/entity/favorite.entity.js';
import { Member } from '../../dist/entity/member.entity.js';
import { Rating } from '../../dist/entity/rating.entity.js';
import { setupOpenApi } from '../../dist/openapi.js';
import { AuthService } from '../../dist/service/auth.service.js';
import { FavoriteService } from '../../dist/service/favorite.service.js';
import { MemberService } from '../../dist/service/member.service.js';
import { MovieRecordService } from '../../dist/service/movie-record.service.js';
import { RatingService } from '../../dist/service/rating.service.js';
import { setupApp } from '../../dist/setup-app.js';

const entities = [Member, Rating, Favorite];

export async function createTestApp() {
  class TestModule {}
  Module({
    imports: [
      JwtModule.register({
        secret: randomBytes(32).toString('hex'),
        signOptions: { algorithm: 'HS256', expiresIn: 600 },
        verifyOptions: { algorithms: ['HS256'] },
      }),
      TypeOrmModule.forRoot({
        type: 'sqljs',
        entities,
        synchronize: false,
        autoSave: false,
        retryAttempts: 1,
      }),
      TypeOrmModule.forFeature(entities),
    ],
    controllers: [
      AuthController,
      MemberController,
      RatingController,
      FavoriteController,
      MovieRecordController,
    ],
    providers: [
      AuthService,
      AuthGuard,
      MemberService,
      RatingService,
      FavoriteService,
      MovieRecordService,
    ],
  })(TestModule);

  const app = await NestFactory.create(TestModule, {
    logger: false,
    abortOnError: false,
  });
  try {
    const db = app.get(DataSource);
    const mysqlSchema = await readFile(
      new URL('../../sql/schema.sql', import.meta.url),
      'utf8',
    );
    // SQLite auto-generates ROWIDs only for INTEGER PRIMARY KEY.
    const sqliteSchema = mysqlSchema
      .replaceAll(
        'BIGINT AUTO_INCREMENT PRIMARY KEY',
        'INTEGER PRIMARY KEY AUTOINCREMENT',
      )
      .replaceAll(' ON UPDATE CURRENT_TIMESTAMP', '')
      .replace(/UNIQUE KEY (\w+) \(/g, 'CONSTRAINT $1 UNIQUE (');
    await db.query('PRAGMA foreign_keys = ON');
    for (const statement of sqliteSchema
      .split(';')
      .map((sql) => sql.trim())
      .filter(Boolean)) {
      await db.query(statement);
    }
    setupApp(app);
    setupOpenApi(app);
    await app.init();
    return { app, db };
  } catch (error) {
    await app.close();
    throw error;
  }
}
