import { BadRequestException } from '@nestjs/common';
import type { ArgumentMetadata, PipeTransform } from '@nestjs/common';

export class SafeIdPipe implements PipeTransform<string, string> {
  constructor(
    private readonly invalidId = (message: string): Error =>
      new BadRequestException(message),
  ) {}

  transform(value: string, metadata: ArgumentMetadata): string {
    const id = Number(value);
    if (!/^[1-9]\d*$/.test(value) || !Number.isSafeInteger(id)) {
      throw this.invalidId(`${metadata.data}는 양의 안전 정수여야 합니다.`);
    }
    return value;
  }
}
