import { BadRequestException, Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { hash } from 'bcrypt';
import { Not, Repository } from 'typeorm';
import { ApiException } from '../api-exception.js';
import { MemberInfoResponseDto } from '../dto/member-info.dto.js';
import type { MemberUpdateRequestDto } from '../dto/member-info.dto.js';
import { toApiId } from '../dto/api-id.js';
import type { SignupDto, SignupResult } from '../dto/signup.dto.js';
import { uniqueViolationKey, writeConflict } from '../write-errors.js';
import { Member } from '../entity/member.entity.js';
import { AvailabilityResponseDto } from '../dto/availability-response.dto.js';

@Injectable()
export class MemberService {
  constructor(
    @InjectRepository(Member) private readonly members: Repository<Member>,
  ) {}

  async signup({
    email,
    nickname,
    password,
  }: SignupDto): Promise<SignupResult> {
    if (Buffer.byteLength(password, 'utf8') > 72) {
      throw new BadRequestException(
        '비밀번호는 UTF-8 기준 72바이트 이하여야 합니다.',
      );
    }
    if (await this.members.existsBy({ email })) throw writeConflict('email');
    if (await this.members.existsBy({ nickname }))
      throw writeConflict('nickname');

    const member = await this.members.save(
      this.members.create({
        email,
        nickname,
        password: await hash(password, 10),
      }),
    );
    return {
      memberId: toApiId(member.memberId),
      email: member.email,
      nickname: member.nickname,
    };
  }

  async getMyInfo(memberId: string): Promise<MemberInfoResponseDto> {
    return MemberInfoResponseDto.from(await this.requireMember(memberId));
  }

  async updateMyInfo(
    memberId: string,
    { nickname }: MemberUpdateRequestDto,
  ): Promise<MemberInfoResponseDto> {
    const member = await this.requireMember(memberId);
    if (await this.members.existsBy({ nickname, memberId: Not(memberId) })) {
      throw new ApiException('MEMBER409_1');
    }
    try {
      const result = await this.members.update(memberId, { nickname });
      if (result.affected === 0) throw new ApiException('MEMBER404_1');
    } catch (error) {
      if (uniqueViolationKey(error) === 'nickname') {
        throw new ApiException('MEMBER409_1');
      }
      throw error;
    }
    member.nickname = nickname;
    return MemberInfoResponseDto.from(member);
  }

  private async requireMember(memberId: string): Promise<Member> {
    const member = await this.members.findOneBy({ memberId });
    if (!member) throw new ApiException('MEMBER404_1');
    return member;
  }

  async checkNickname(nickname: string): Promise<AvailabilityResponseDto> {
    return new AvailabilityResponseDto(
      !(await this.members.existsBy({ nickname })),
    );
  }

  async checkEmail(email: string): Promise<AvailabilityResponseDto> {
    return new AvailabilityResponseDto(
      !(await this.members.existsBy({ email })),
    );
  }
}
