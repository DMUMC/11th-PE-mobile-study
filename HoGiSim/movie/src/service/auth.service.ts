import { randomBytes } from 'node:crypto';
import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import { compare, hashSync } from 'bcrypt';
import { Repository } from 'typeorm';
import { ApiException } from '../api-exception.js';
import type { LoginRequestDto, LoginResult } from '../dto/login-request.dto.js';
import { Member } from '../entity/member.entity.js';

@Injectable()
export class AuthService {
  private readonly fallbackHash = hashSync(randomBytes(32).toString('hex'), 10);

  constructor(
    @InjectRepository(Member) private readonly members: Repository<Member>,
    private readonly jwt: JwtService,
  ) {}

  async login({ email, password }: LoginRequestDto): Promise<LoginResult> {
    if (Buffer.byteLength(password, 'utf8') > 72) {
      throw new ApiException('AUTH401_1');
    }
    const member = await this.members.findOne({
      where: { email },
      select: { memberId: true, email: true, nickname: true, password: true },
    });
    // Run the same bcrypt comparison when the email is unknown.
    const matched = await compare(
      password,
      member?.password ?? this.fallbackHash,
    );
    if (!member || !matched) throw new ApiException('AUTH401_1');

    const accessToken = await this.jwt.signAsync({
      sub: String(member.memberId),
      email: member.email,
    });
    return { nickname: member.nickname, accessToken };
  }
}
