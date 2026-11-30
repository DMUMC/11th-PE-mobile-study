import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiBody,
  ApiOperation,
  ApiParam,
  ApiResponse,
  ApiTags,
} from '@nestjs/swagger';
import {
  ApiFailure,
  ApiQueryValidationFailure,
  ApiSessionErrors,
  ApiSuccess,
  availabilityResult,
  memberInfoResult,
  nicknameInput,
  signupInput,
  signupResult,
} from '../openapi.js';
import { AuthGuard, LoginMember } from '../auth.guard.js';
import { MemberUpdateRequestDto } from '../dto/member-info.dto.js';
import { SignupDto } from '../dto/signup.dto.js';
import { success } from '../dto/api-response.js';
import { MemberService } from '../service/member.service.js';
import { EmailParamsDto, NicknameParamsDto } from '../dto/member-params.dto.js';
import type { AvailabilityResponseDto } from '../dto/availability-response.dto.js';

@ApiTags('회원')
@Controller('members')
export class MemberController {
  constructor(private readonly memberService: MemberService) {}

  @Post()
  @ApiOperation({
    summary: '이메일, 닉네임, 비밀번호로 회원가입',
    description: '공개 API입니다.',
  })
  @ApiBody({ schema: signupInput })
  @ApiSuccess(201, '회원가입에 성공했습니다.', signupResult)
  @ApiFailure(400, '가입 입력을 확인해 주세요.', 'COMMON400')
  @ApiFailure(
    409,
    '이메일 또는 닉네임을 이미 사용 중입니다.',
    'MEMBER4091',
    'MEMBER4092',
  )
  async signup(@Body() dto: SignupDto) {
    return success(
      201,
      '회원가입에 성공했습니다.',
      await this.memberService.signup(dto),
    );
  }

  @Get('me')
  @ApiOperation({ summary: '로그인한 회원의 내 정보 조회' })
  @ApiSuccess(200, '회원 정보를 조회했습니다.', memberInfoResult)
  @ApiSessionErrors()
  @ApiFailure(404, '해당 회원을 찾을 수 없습니다.', 'MEMBER404_1')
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
  @ApiOperation({ summary: '로그인한 회원의 닉네임 수정' })
  @ApiBody({ schema: nicknameInput })
  @ApiSuccess(200, '회원 정보를 수정했습니다.', memberInfoResult)
  @ApiFailure(400, '닉네임 입력을 확인해 주세요.', 'COMMON400')
  @ApiSessionErrors()
  @ApiFailure(404, '해당 회원을 찾을 수 없습니다.', 'MEMBER404_1')
  @ApiFailure(409, '이미 사용 중인 닉네임입니다.', 'MEMBER409_1')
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
  @ApiOperation({
    summary: '닉네임 사용 가능 여부 조회',
    description: '공개 API입니다.',
  })
  @ApiParam({
    name: 'nickname',
    schema: { type: 'string', minLength: 2, maxLength: 12, example: '영화팬' },
  })
  @ApiResponse({
    status: 200,
    description: '닉네임 사용 가능 여부',
    schema: availabilityResult,
  })
  @ApiQueryValidationFailure()
  checkNickname(
    @Param() params: NicknameParamsDto,
  ): Promise<AvailabilityResponseDto> {
    return this.memberService.checkNickname(params.nickname);
  }

  @Get('email/:email')
  @ApiOperation({
    summary: '이메일 사용 가능 여부 조회',
    description: '공개 API입니다.',
  })
  @ApiParam({
    name: 'email',
    schema: {
      type: 'string',
      format: 'email',
      maxLength: 254,
      example: 'movie@example.com',
    },
  })
  @ApiResponse({
    status: 200,
    description: '이메일 사용 가능 여부',
    schema: availabilityResult,
  })
  @ApiQueryValidationFailure()
  checkEmail(
    @Param() params: EmailParamsDto,
  ): Promise<AvailabilityResponseDto> {
    return this.memberService.checkEmail(params.email);
  }
}
