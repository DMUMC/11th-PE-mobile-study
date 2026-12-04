import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  Injectable,
} from '@nestjs/common';
import { createHmac, timingSafeEqual } from 'node:crypto';
import type { Request } from 'express';
import { apiError } from './api-error';
const header = Buffer.from(
  JSON.stringify({ alg: 'HS256', typ: 'JWT' }),
).toString('base64url');
type AuthRequest = Request & { memberId: number };
export const unauthorized = () =>
  apiError(401, 'AUTH401_1', '인증이 필요합니다.');
@Injectable()
export class AccessTokens {
  private sign(value: string) {
    const secret = process.env.JWT_SECRET;
    if (!secret || Buffer.byteLength(secret) < 32)
      throw new Error('Set JWT_SECRET to at least 32 bytes.');
    return createHmac('sha256', secret).update(value).digest('base64url');
  }
  issue(id: number) {
    const iat = Math.floor(Date.now() / 1000),
      body = Buffer.from(
        JSON.stringify({ sub: String(id), iat, exp: iat + 3600 }),
      ).toString('base64url');
    return header + '.' + body + '.' + this.sign(header + '.' + body);
  }
  verify(value?: string) {
    if (!value) throw unauthorized();
    const match = /^Bearer ([\w-]+)\.([\w-]+)\.([\w-]{43})$/i.exec(value);
    if (!match || match[1] !== header)
      throw apiError(401, 'AUTH401_2', '유효하지 않은 토큰입니다.');
    const sig = this.sign(match[1] + '.' + match[2]);
    if (!timingSafeEqual(Buffer.from(sig), Buffer.from(match[3])))
      throw apiError(401, 'AUTH401_3', '토큰 서명이 유효하지 않습니다.');
    let claims: { sub: string; exp: number };
    try {
      claims = JSON.parse(Buffer.from(match[2], 'base64url').toString());
    } catch {
      throw apiError(401, 'AUTH401_2', '토큰 형식 오류');
    }
    if (
      typeof claims.sub !== 'string' ||
      !/^(?:[1-9]\d*)$/.test(claims.sub) ||
      Number(claims.sub) > 2147483647 ||
      !Number.isSafeInteger(claims.exp)
    )
      throw apiError(401, 'AUTH401_2', '토큰 클레임 오류');
    if (claims.exp <= Math.floor(Date.now() / 1000))
      throw apiError(401, 'AUTH401_4', '세션이 만료되었습니다.');
    return Number(claims.sub);
  }
}
@Injectable()
export class JwtGuard implements CanActivate {
  constructor(private readonly tokens: AccessTokens) {}
  canActivate(context: ExecutionContext) {
    const r = context.switchToHttp().getRequest<AuthRequest>();
    r.memberId = this.tokens.verify(r.headers.authorization);
    return true;
  }
}
export const CurrentMember = createParamDecorator(
  (_: unknown, context: ExecutionContext) =>
    context.switchToHttp().getRequest<AuthRequest>().memberId,
);
