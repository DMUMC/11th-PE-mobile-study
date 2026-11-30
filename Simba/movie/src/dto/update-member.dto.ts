import { ApiProperty } from '@nestjs/swagger';
import { IsString, Length } from 'class-validator';

// PATCH /members/me 요청 본문
export class UpdateMemberDto {
  @ApiProperty({ description: '바꿀 닉네임 (2~12자)', example: '새닉네임' })
  @IsString({ message: '닉네임은 문자열이어야 합니다.' })
  @Length(2, 12, { message: '닉네임은 2~12자여야 합니다.' })
  nickname: string;
}
