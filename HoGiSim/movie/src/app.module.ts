import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { JwtModule } from '@nestjs/jwt';
import { AuthGuard } from './auth.guard.js';
import { AuthController } from './controller/auth.controller.js';
import { AuthService } from './service/auth.service.js';
import { Member } from './entity/member.entity.js';
import { Rating } from './entity/rating.entity.js';
import { MemberController } from './controller/member.controller.js';
import { RatingController } from './controller/rating.controller.js';
import { MemberService } from './service/member.service.js';
import { RatingService } from './service/rating.service.js';

import { Favorite } from './entity/favorite.entity.js';
import { FavoriteController } from './controller/favorite.controller.js';
import { MovieRecordController } from './controller/movie-record.controller.js';
import { FavoriteService } from './service/favorite.service.js';
import { MovieRecordService } from './service/movie-record.service.js';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    JwtModule.registerAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => {
        const secret = config.getOrThrow<string>('JWT_SECRET');
        const expiresIn = Number(config.get('JWT_ACCESS_EXPIRATION', 3600));
        if (Buffer.byteLength(secret.trim(), 'utf8') < 32) {
          throw new Error('JWT_SECRET must contain at least 32 bytes.');
        }
        if (!Number.isSafeInteger(expiresIn) || expiresIn <= 0) {
          throw new Error(
            'JWT_ACCESS_EXPIRATION must be a positive integer in seconds.',
          );
        }
        return {
          secret,
          signOptions: { algorithm: 'HS256', expiresIn },
          verifyOptions: { algorithms: ['HS256'] },
        };
      },
    }),
    TypeOrmModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        type: 'mysql' as const,
        host: config.get<string>('DB_HOST', '127.0.0.1'),
        port: Number(config.get('DB_PORT', 3307)),
        username: config.get<string>('DB_USER', 'root'),
        password: config.getOrThrow<string>('DB_PASSWORD'),
        database: config.get<string>('DB_NAME', 'umc_movie'),
        autoLoadEntities: true,
        synchronize: false,
        supportBigNumbers: true,
        bigNumberStrings: true,
        timezone: 'Z',
        retryAttempts: 1,
      }),
    }),
    TypeOrmModule.forFeature([Member, Rating, Favorite]),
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
})
export class AppModule {}
