import { createParamDecorator, Injectable } from '@nestjs/common';
import type { CanActivate, ExecutionContext } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import type { Request } from 'express';
import { ApiException } from './api-exception.js';

const authenticatedMember = Symbol('authenticatedMember');

interface AuthenticatedRequest extends Request {
  [authenticatedMember]?: string;
}

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(private readonly jwt: JwtService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const authorization = request.headers.authorization;
    if (!authorization) throw new ApiException('AUTH401_2');

    const token = /^Bearer[ \t]+(\S+)$/i.exec(authorization)?.[1];
    if (!token) throw new ApiException('AUTH401_3');

    let claims: { sub?: unknown; exp?: unknown };
    try {
      claims = await this.jwt.verifyAsync(token);
    } catch (error) {
      throw new ApiException(
        error instanceof Error && error.name === 'TokenExpiredError'
          ? 'AUTH401_4'
          : 'AUTH401_3',
      );
    }
    const { sub, exp } = claims;
    if (
      typeof sub !== 'string' ||
      !/^[1-9]\d*$/.test(sub) ||
      !Number.isSafeInteger(Number(sub)) ||
      typeof exp !== 'number' ||
      !Number.isSafeInteger(exp)
    ) {
      throw new ApiException('AUTH401_3');
    }
    request[authenticatedMember] = sub;
    return true;
  }
}

export const LoginMember = createParamDecorator(
  (_: unknown, context: ExecutionContext): string => {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const memberId = request[authenticatedMember];
    if (!memberId) throw new ApiException('AUTH401_2');
    return memberId;
  },
);
