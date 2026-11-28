import { Body, Controller, HttpCode, HttpStatus, Post } from '@nestjs/common';
import { ApiBody, ApiOperation, ApiTags } from '@nestjs/swagger';
import { ApiFailure, ApiSuccess, loginInput, loginResult } from '../openapi.js';
import { success } from '../dto/api-response.js';
import { LoginRequestDto } from '../dto/login-request.dto.js';
import { AuthService } from '../service/auth.service.js';

@ApiTags('인증')
@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Post('login')
  @ApiOperation({
    summary: '이메일과 비밀번호로 로그인하고 JWT 발급',
    description:
      '공개 API입니다. accessToken을 복사한 뒤 Authorize에 토큰 값만 입력하세요.',
  })
  @ApiBody({ schema: loginInput })
  @ApiSuccess(200, '로그인에 성공했습니다.', loginResult)
  @ApiFailure(400, '이메일과 비밀번호 입력을 확인해 주세요.', 'COMMON400')
  @ApiFailure(401, '이메일 또는 비밀번호가 올바르지 않습니다.', 'AUTH401_1')
  @HttpCode(HttpStatus.OK)
  async login(@Body() dto: LoginRequestDto) {
    return success(200, '로그인에 성공했습니다.', await this.auth.login(dto));
  }
}
