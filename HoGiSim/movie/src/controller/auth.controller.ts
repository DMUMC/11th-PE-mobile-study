import { Body, Controller, HttpCode, HttpStatus, Post } from '@nestjs/common';
import { success } from '../dto/api-response.js';
import { LoginRequestDto } from '../dto/login-request.dto.js';
import { AuthService } from '../service/auth.service.js';

@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Post('login')
  @HttpCode(HttpStatus.OK)
  async login(@Body() dto: LoginRequestDto) {
    return success(200, '로그인에 성공했습니다.', await this.auth.login(dto));
  }
}
