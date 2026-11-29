import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiOperation, ApiParam, ApiTags } from '@nestjs/swagger';
import { ErrorStatus } from '../common/error-status';
import {
  ApiAuth,
  ApiFailure,
  ApiSuccess,
  ApiValidationFailure,
} from '../common/swagger';
import { LoginMember } from '../decorator/login-member.decorator';
import { EmailParamDto, NicknameParamDto } from '../dto/check-param.dto';
import { CheckResponseDto } from '../dto/check-response.dto';
import { CreateMemberDto } from '../dto/create-member.dto';
import { MemberResponseDto } from '../dto/member-response.dto';
import { UpdateMemberDto } from '../dto/update-member.dto';
import { AuthGuard } from '../guard/auth.guard';
import { MemberService } from '../service/member.service';

const MEMBER_EXAMPLE = {
  memberId: 1,
  email: 'simba@umc.com',
  nickname: '심바',
  createdAt: '2026-11-29T12:00:00.000Z',
};

// 회원가입·중복 확인은 공개 API, 내 정보(/members/me)만 토큰이 필요하다.
// 그래서 @ApiAuth()(= @ApiBearerAuth + 401 예시)를 클래스가 아니라 메서드에 붙인다.
@ApiTags('Member')
@Controller('members')
export class MemberController {
  constructor(private readonly memberService: MemberService) {}

  // POST /members — 회원가입
  @Post()
  @HttpCode(201)
  @ApiOperation({ summary: '회원가입' })
  @ApiSuccess(201, MEMBER_EXAMPLE)
  @ApiValidationFailure(
    '비밀번호는 대문자, 소문자, 숫자, 특수문자를 모두 포함해야 합니다.',
  )
  @ApiFailure(
    ErrorStatus.MEMBER_NICKNAME_DUPLICATED,
    ErrorStatus.MEMBER_EMAIL_DUPLICATED,
  )
  signUp(@Body() dto: CreateMemberDto): Promise<MemberResponseDto> {
    return this.memberService.signUp(dto);
  }

  // GET /members/me — 내 정보 조회 (로그인 필요)
  @Get('me')
  @UseGuards(AuthGuard)
  @ApiAuth()
  @ApiOperation({ summary: '내 정보 조회' })
  @ApiSuccess(200, MEMBER_EXAMPLE)
  @ApiFailure(ErrorStatus.MEMBER_NOT_FOUND)
  getMyInfo(@LoginMember() memberId: number): Promise<MemberResponseDto> {
    return this.memberService.getMyInfo(memberId);
  }

  // PATCH /members/me — 닉네임 변경 (로그인 필요)
  @Patch('me')
  @UseGuards(AuthGuard)
  @ApiAuth()
  @ApiOperation({ summary: '내 정보 수정 (닉네임 변경)' })
  @ApiSuccess(200, { ...MEMBER_EXAMPLE, nickname: '새닉네임' })
  @ApiValidationFailure('닉네임은 2~12자여야 합니다.')
  @ApiFailure(
    ErrorStatus.MEMBER_NOT_FOUND,
    ErrorStatus.MEMBER_NICKNAME_DUPLICATED,
  )
  updateMyInfo(
    @LoginMember() memberId: number,
    @Body() dto: UpdateMemberDto,
  ): Promise<MemberResponseDto> {
    return this.memberService.updateMyInfo(memberId, dto);
  }

  // GET /members/nickname/{nickname}
  @Get('nickname/:nickname')
  @ApiOperation({ summary: '닉네임 중복 확인 (사용 가능하면 true)' })
  @ApiParam({ name: 'nickname', description: '2~12자', example: '심바' })
  @ApiSuccess(200, { available: true })
  @ApiValidationFailure('닉네임은 2~12자여야 합니다.')
  checkNickname(@Param() params: NicknameParamDto): Promise<CheckResponseDto> {
    return this.memberService.checkNickname(params.nickname);
  }

  // GET /members/email/{email}
  @Get('email/:email')
  @ApiOperation({ summary: '이메일 중복 확인 (사용 가능하면 true)' })
  @ApiParam({ name: 'email', example: 'simba@umc.com' })
  @ApiSuccess(200, { available: true })
  @ApiValidationFailure('올바른 이메일 형식이 아닙니다.')
  checkEmail(@Param() params: EmailParamDto): Promise<CheckResponseDto> {
    return this.memberService.checkEmail(params.email);
  }
}
