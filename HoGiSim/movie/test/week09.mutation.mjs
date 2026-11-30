import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  cp,
  mkdtemp,
  readFile,
  realpath,
  rm,
  writeFile,
} from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const project = fileURLToPath(new URL('../', import.meta.url));
const cache = await realpath(path.join(project, 'node_modules'));
const sandbox = await mkdtemp(path.join(cache, '.week09-mutation-'));
const files = ['dist', 'test', 'sql/schema.sql', 'package.json'];

async function expectFailure(file, from, to, testFile, pattern, expected) {
  const compiledFile = path.join(sandbox, 'dist', file);
  const source = await readFile(compiledFile, 'utf8');
  assert.equal(
    source.split(from).length,
    2,
    '변형할 코드가 정확히 한 번 나타나야 합니다.',
  );
  await writeFile(compiledFile, source.replace(from, to));
  try {
    const result = spawnSync(
      process.execPath,
      ['--test', '--test-name-pattern', pattern, testFile],
      { cwd: sandbox, encoding: 'utf8' },
    );
    if (result.error) throw result.error;
    const output = result.stdout + result.stderr;
    assert.equal(result.status, 1, output);
    assert.match(output, expected);
    return output
      .split(/\r?\n/)
      .find((line) => expected.test(line))
      ?.trim();
  } finally {
    await writeFile(compiledFile, source);
  }
}

try {
  for (const name of files)
    await cp(path.join(project, name), path.join(sandbox, name), {
      recursive: true,
    });
  const favorite = await expectFailure(
    'repository/movie-writes.js',
    'if (await favorites.existsBy(key))',
    'if (false)',
    'test/week09.unit.test.mjs',
    'FAVORITE409_1',
    /Missing expected rejection/,
  );
  const rollback = await expectFailure(
    'service/movie-record.service.js',
    'this.dataSource.transaction(async (manager) => {',
    '((run) => run(this.dataSource.manager))(async (manager) => {',
    'test/week09.e2e.test.mjs',
    '기존 즐겨찾기는 남는다',
    /평점 개수는 트랜잭션 실패 전과 같아야 한다/,
  );
  process.stdout.write(
    [
      '즐겨찾기 중복 검사 제거 → 단위 테스트 실패',
      favorite,
      '트랜잭션 제거 → 통합 테스트 실패',
      rollback,
    ].join('\n') + '\n',
  );
} finally {
  const verified = await realpath(sandbox);
  assert.equal(path.dirname(verified), cache);
  assert.ok(path.basename(verified).startsWith('.week09-mutation-'));
  await rm(verified, { recursive: true, force: true });
}
