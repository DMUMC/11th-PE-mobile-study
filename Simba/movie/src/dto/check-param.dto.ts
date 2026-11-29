import { ApiProperty } from '@nestjs/swagger';
import { IsEmail, IsString, Length } from 'class-validator';

// (선택 미션) 형식이 맞지 않으면 중복 여부를 확인하기 전에 400으로 응답한다.
export class NicknameParamDto {
  @ApiProperty({ description: '확인할 닉네임 (2~12자)', example: '심바' })
  @IsString()
  @Length(2, 12, { message: '닉네임은 2~12자여야 합니다.' })
  nickname: string;
}

export class EmailParamDto {
  @ApiProperty({ description: '확인할 이메일', example: 'simba@umc.com' })
  @IsEmail({}, { message: '올바른 이메일 형식이 아닙니다.' })
  email: string;
}
