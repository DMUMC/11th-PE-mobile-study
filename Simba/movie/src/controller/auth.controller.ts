import { Body, Controller, HttpCode, Post } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { ErrorStatus } from '../common/error-status';
import {
  ApiFailure,
  ApiSuccess,
  ApiValidationFailure,
} from '../common/swagger';
import { LoginRequestDto, LoginResponseDto } from '../dto/login.dto';
import { AuthService } from '../service/auth.service';

// 로그인은 토큰을 "받는" API라서 @ApiBearerAuth를 붙이지 않는다(공개 API).
@ApiTags('Auth')
@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  // POST /auth/login — 새 리소스를 만들지 않으므로 201이 아니라 200
  @Post('login')
  @HttpCode(200)
  @ApiOperation({ summary: '로그인 (accessToken 발급)' })
  @ApiSuccess(200, {
    nickname: '심바',
    accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
  })
  @ApiValidationFailure('올바른 이메일 형식이 아닙니다.')
  @ApiFailure(ErrorStatus.AUTH_LOGIN_FAILED)
  login(@Body() dto: LoginRequestDto): Promise<LoginResponseDto> {
    return this.authService.login(dto);
  }
}
