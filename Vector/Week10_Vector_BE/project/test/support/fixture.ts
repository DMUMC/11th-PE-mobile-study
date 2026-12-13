import 'reflect-metadata';
import { Module } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { getRepositoryToken } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';
import { randomBytes } from 'node:crypto';
import { Duplex } from 'node:stream';
import type { Server } from 'node:http';
import { AccessTokens, JwtGuard } from '../../src/movielog/auth';
import { Member } from '../../src/movielog/member.entity';
import { Rating } from '../../src/movielog/rating.entity';
import { Favorite } from '../../src/movielog/favorite.entity';
import { MembersService } from '../../src/movielog/members.service';
import { RatingsService } from '../../src/movielog/ratings.service';
import { FavoritesService } from '../../src/movielog/favorites.service';
import { MovieLogController } from '../../src/movielog/movielog.controller';
import { FavoritesController } from '../../src/movielog/favorites.controller';
import { DocsController } from '../../src/docs/docs.controller';
type Row = Record<string, unknown>;
function repository(unique: (a: Row, b: Row) => boolean) {
  const rows: Row[] = [];
  const match = (r: Row, c: Row) =>
    Object.entries(c).every(([k, v]) => r[k] === v);
  return {
    rows,
    existsBy: async (c: Row) => rows.some((r) => match(r, c)),
    find: async ({ where }: { where: Row }) =>
      rows.filter((r) => match(r, where)),
    findBy: async (c: Row) => rows.filter((r) => match(r, c)),
    findOne: async ({ where }: { where: Row }) =>
      rows.find((r) => match(r, where)),
    findOneBy: async (c: Row) => rows.find((r) => match(r, c)),
    save: async (v: Row) => {
      if (rows.some((r) => unique(r, v)))
        throw { driverError: { code: 'ER_DUP_ENTRY' } };
      const row = {
        id: Math.max(0, ...rows.map((r) => r.id as number)) + 1,
        ...v,
      };
      rows.push(row);
      return row;
    },
    update: async (c: Row, v: Row) => {
      const row = rows.find((r) => match(r, c));
      if (row) {
        if (rows.some((r) => r !== row && unique(r, { ...row, ...v })))
          throw { driverError: { code: 'ER_DUP_ENTRY' } };
        Object.assign(row, v);
      }
      return { affected: row ? 1 : 0 };
    },
    delete: async (c: Row) => {
      const i = rows.findIndex((r) => match(r, c));
      if (i >= 0) rows.splice(i, 1);
      return { affected: i >= 0 ? 1 : 0 };
    },
  };
}
export async function createFixture() {
  const old = process.env.JWT_SECRET;
  process.env.JWT_SECRET = randomBytes(32).toString('hex');
  const members = repository(
    (a, b) => a.email === b.email || a.nickname === b.nickname,
  );
  members.rows.push(
    {
      id: 1,
      nickname: 'Vector',
      email: 'movie@example.com',
      createdAt: '2026-10-10T00:00:00Z',
    },
    { id: 2, nickname: 'Other', email: 'other@example.com' },
  );
  const unique = (a: Row, b: Row) =>
    a.memberId === b.memberId && a.movieId === b.movieId;
  const ratings = repository(unique),
    favorites = repository(unique);
  const repos = new Map<unknown, ReturnType<typeof repository>>([
    [Member, members],
    [Rating, ratings],
    [Favorite, favorites],
  ]);
  let queue = Promise.resolve();
  const source = {
    transaction: async (
      action: (m: {
        getRepository: (t: unknown) => ReturnType<typeof repository>;
      }) => Promise<unknown>,
    ) => {
      const previous = queue;
      let release!: () => void;
      queue = new Promise<void>((r) => {
        release = r;
      });
      await previous;
      const snapshot = [...repos].map(([type, repo]) => ({
        type,
        rows: structuredClone(repo.rows),
      }));
      try {
        return await action({ getRepository: (t) => repos.get(t)! });
      } catch (e) {
        for (const entry of snapshot)
          repos.get(entry.type)!.rows.splice(0, Infinity, ...entry.rows);
        throw e;
      } finally {
        release();
      }
    },
  };
  class FixtureModule {}
  Module({
    controllers: [MovieLogController, FavoritesController, DocsController],
    providers: [
      AccessTokens,
      JwtGuard,
      MembersService,
      RatingsService,
      FavoritesService,
      { provide: getRepositoryToken(Member), useValue: members },
      { provide: getRepositoryToken(Rating), useValue: ratings },
      { provide: getRepositoryToken(Favorite), useValue: favorites },
      { provide: DataSource, useValue: source },
    ],
  })(FixtureModule);
  const app = await NestFactory.create(FixtureModule, { logger: false });
  await app.init();
  const tokens = new AccessTokens();
  return {
    app,
    token: tokens.issue(1),
    other: tokens.issue(2),
    ratings,
    favorites,
    close: async () => {
      await app.close();
      if (old === undefined) delete process.env.JWT_SECRET;
      else process.env.JWT_SECRET = old;
    },
  };
}
export interface TestResponse {
  status: number;
  body: unknown;
  raw: Buffer;
  headers: Record<string, string>;
}
export function send(
  server: Server,
  method: string,
  path: string,
  body?: unknown,
  token?: string,
): Promise<TestResponse> {
  return new Promise((resolve, reject) => {
    const chunks: Buffer[] = [];
    const timer = setTimeout(() => {
      reject(new Error('HTTP fixture timeout'));
      socket.destroy();
    }, 5000);
    const socket = new Duplex({
      read() {},
      write(chunk: Buffer, _encoding, cb) {
        chunks.push(Buffer.from(chunk));
        cb();
      },
      final(cb) {
        try {
          const out = Buffer.concat(chunks),
            i = out.indexOf('\r\n\r\n'),
            head = out.subarray(0, i).toString(),
            raw = out.subarray(i + 4);
          const headers: Record<string, string> = {};
          for (const line of head.split('\r\n').slice(1)) {
            const n = line.indexOf(':');
            headers[line.slice(0, n).toLowerCase()] = line.slice(n + 1).trim();
          }
          clearTimeout(timer);
          resolve({
            status: Number(head.split(' ')[1]),
            headers,
            raw,
            body:
              headers['content-type']?.includes('json') && raw.length
                ? JSON.parse(raw.toString())
                : raw.toString(),
          });
          cb();
        } catch (e) {
          clearTimeout(timer);
          cb(e as Error);
        }
      },
    });
    socket.on('error', (e) => {
      clearTimeout(timer);
      reject(e);
    });
    const json = body === undefined ? '' : JSON.stringify(body),
      lines = [
        `${method} ${path} HTTP/1.1`,
        'Host: fixture.local',
        'Connection: close',
      ];
    if (token) lines.push('Authorization: Bearer ' + token);
    if (json)
      lines.push(
        'Content-Type: application/json',
        'Content-Length: ' + Buffer.byteLength(json),
      );
    server.emit('connection', socket);
    socket.push(lines.join('\r\n') + '\r\n\r\n' + json);
  });
}
