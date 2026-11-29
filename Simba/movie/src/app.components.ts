import { AuthController } from './controller/auth.controller';
import { FavoriteController } from './controller/favorite.controller';
import { MemberController } from './controller/member.controller';
import { MovieRecordController } from './controller/movie-record.controller';
import { RatingController } from './controller/rating.controller';
import { Favorite } from './entity/favorite.entity';
import { Member } from './entity/member.entity';
import { Rating } from './entity/rating.entity';
import { AuthGuard } from './guard/auth.guard';
import { AuthService } from './service/auth.service';
import { FavoriteService } from './service/favorite.service';
import { MemberService } from './service/member.service';
import { MovieRecordService } from './service/movie-record.service';
import { RatingService } from './service/rating.service';

// 9주차: AppModule과 통합 테스트(test/utils/test-app.ts)가 같은 구성을 쓰도록 목록을 분리했다.
// 테스트가 app.module.ts를 import 하면 MySQL용 TypeOrmModule.forRoot()까지 평가되므로 별도 파일로 둔다.
export const ENTITIES = [Member, Rating, Favorite];

export const CONTROLLERS = [
  AuthController,
  MemberController,
  RatingController,
  FavoriteController,
  MovieRecordController,
];

export const PROVIDERS = [
  AuthService,
  MemberService,
  RatingService,
  FavoriteService,
  MovieRecordService,
  AuthGuard,
];
