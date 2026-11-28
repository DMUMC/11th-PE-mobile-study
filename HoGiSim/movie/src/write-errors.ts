import { ConflictException } from '@nestjs/common';
import { QueryFailedError } from 'typeorm';

const conflicts = {
  email: {
    code: 'MEMBER4091',
    message: '이미 사용 중인 이메일입니다.',
  },
  nickname: {
    code: 'MEMBER4092',
    message: '이미 사용 중인 닉네임입니다.',
  },
  uk_favorite_member_movie: {
    code: 'FAVORITE409_1',
    message: '이미 이 영화를 즐겨찾기하셨습니다.',
  },
  uk_rating_member_movie: {
    code: 'RATING409_1',
    message: '이미 이 영화에 평점을 남기셨습니다.',
  },
} as const;

export function writeConflict(key: keyof typeof conflicts): ConflictException {
  return new ConflictException(conflicts[key]);
}

export function isUniqueViolation(error: unknown): boolean {
  if (!(error instanceof QueryFailedError)) return false;
  const driver: unknown = error.driverError;
  return (
    driver instanceof Error &&
    'code' in driver &&
    driver.code === 'ER_DUP_ENTRY'
  );
}

export function uniqueViolationKey(error: unknown): string | undefined {
  if (!(error instanceof QueryFailedError) || !isUniqueViolation(error)) return;
  // MySQL can return either 'email' or a qualified key such as 'member.email'.
  return /for key ['`](?:[^'`]+\.)?([^.'`]+)['`]$/i.exec(
    error.driverError.message,
  )?.[1];
}

export function uniqueConflict(key: string | undefined): ConflictException {
  switch (key) {
    case 'email':
    case 'nickname':
    case 'uk_rating_member_movie':
    case 'uk_favorite_member_movie':
      return writeConflict(key);
    default:
      return new ConflictException('이미 존재하는 데이터입니다.');
  }
}
