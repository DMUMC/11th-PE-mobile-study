import { HttpException, HttpStatus } from '@nestjs/common';

const failures = {
  COMMON400: [HttpStatus.BAD_REQUEST, '잘못된 요청입니다.'],
  FAVORITE404_1: [HttpStatus.NOT_FOUND, '즐겨찾기한 영화를 찾을 수 없습니다.'],
  AUTH401_1: [
    HttpStatus.UNAUTHORIZED,
    '이메일 또는 비밀번호가 올바르지 않습니다.',
  ],
  AUTH401_2: [HttpStatus.UNAUTHORIZED, '로그인이 필요한 요청입니다.'],
  AUTH401_3: [HttpStatus.UNAUTHORIZED, '유효하지 않은 토큰입니다.'],
  AUTH401_4: [
    HttpStatus.UNAUTHORIZED,
    '토큰이 만료되었습니다. 다시 로그인해주세요.',
  ],
  MEMBER404_1: [HttpStatus.NOT_FOUND, '해당 회원을 찾을 수 없습니다.'],
  MEMBER409_1: [HttpStatus.CONFLICT, '이미 사용 중인 닉네임입니다.'],
  RATING404_1: [HttpStatus.NOT_FOUND, '해당 평점을 찾을 수 없습니다.'],
  RATING403_1: [
    HttpStatus.FORBIDDEN,
    '본인이 작성한 평점만 수정하거나 삭제할 수 있습니다.',
  ],
  RATING409_1: [HttpStatus.CONFLICT, '이미 이 영화에 평점을 남기셨습니다.'],
} as const;

export class ApiException extends HttpException {
  constructor(code: keyof typeof failures, message?: string) {
    const [status, defaultMessage] = failures[code];
    super({ code, message: message ?? defaultMessage }, status);
  }
}
