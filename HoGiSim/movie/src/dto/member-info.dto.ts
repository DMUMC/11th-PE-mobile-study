import { IsString, Length, Matches } from 'class-validator';
import type { Member } from '../entity/member.entity.js';

export class MemberUpdateRequestDto {
  @IsString()
  @Length(2, 12, { message: '닉네임은 2~12자여야 합니다.' })
  @Matches(/\S/u, { message: '닉네임은 공백만 입력할 수 없습니다.' })
  nickname: string;
}

export class MemberInfoResponseDto {
  email: string;
  nickname: string;
  createdAt: Date;

  static from(member: Member): MemberInfoResponseDto {
    return {
      email: member.email,
      nickname: member.nickname,
      createdAt: member.createdAt,
    };
  }
}
