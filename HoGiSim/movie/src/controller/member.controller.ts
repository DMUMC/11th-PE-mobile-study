import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth } from '@nestjs/swagger';
import { AuthGuard, LoginMember } from '../auth.guard.js';
import { MemberUpdateRequestDto } from '../dto/member-info.dto.js';
import { SignupDto } from '../dto/signup.dto.js';
import { success } from '../dto/api-response.js';
import { MemberService } from '../service/member.service.js';
import { EmailParamsDto, NicknameParamsDto } from '../dto/member-params.dto.js';
import type { AvailabilityResponseDto } from '../dto/availability-response.dto.js';

@Controller('members')
export class MemberController {
  constructor(private readonly memberService: MemberService) {}

  @Post()
  async signup(@Body() dto: SignupDto) {
    return success(
      201,
      '회원가입에 성공했습니다.',
      await this.memberService.signup(dto),
    );
  }

  @Get('me')
  @ApiBearerAuth()
  @UseGuards(AuthGuard)
  async getMyInfo(@LoginMember() memberId: string) {
    return success(
      200,
      '회원 정보를 조회했습니다.',
      await this.memberService.getMyInfo(memberId),
    );
  }

  @Patch('me')
  @ApiBearerAuth()
  @UseGuards(AuthGuard)
  async updateMyInfo(
    @LoginMember() memberId: string,
    @Body() dto: MemberUpdateRequestDto,
  ) {
    const result = await this.memberService.updateMyInfo(memberId, dto);
    return success(200, '회원 정보를 수정했습니다.', result);
  }

  @Get('nickname/:nickname')
  checkNickname(
    @Param() params: NicknameParamsDto,
  ): Promise<AvailabilityResponseDto> {
    return this.memberService.checkNickname(params.nickname);
  }

  @Get('email/:email')
  checkEmail(
    @Param() params: EmailParamsDto,
  ): Promise<AvailabilityResponseDto> {
    return this.memberService.checkEmail(params.email);
  }
}
