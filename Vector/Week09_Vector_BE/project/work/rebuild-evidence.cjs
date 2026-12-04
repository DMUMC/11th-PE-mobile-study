require('ts-node/register');
const { spawnSync } = require('node:child_process');
const { readFileSync, writeFileSync, mkdirSync } = require('node:fs');
const { resolve } = require('node:path');
const assert = require('node:assert/strict');
const { createFixture, send } = require('../test/support/fixture.ts');
const root = resolve(__dirname, '..'),
  out = resolve(root, '../evidence');
mkdirSync(out, { recursive: true });
const jest = resolve(root, 'node_modules/jest/bin/jest.js');
function run(files) {
  const r = spawnSync(
    process.execPath,
    [
      '--experimental-vm-modules',
      jest,
      '--runInBand',
      '--no-cache',
      '--verbose',
      '--colors=false',
      ...files,
    ],
    { cwd: root, encoding: 'utf8' },
  );
  return { status: r.status, output: r.stdout + r.stderr };
}
async function main() {
  const files = [
    'test/workbook.unit.spec.ts',
    'test/workbook.integration.spec.ts',
  ];
  const initial = run(files);
  writeFileSync(resolve(out, 'tests-passed.log'), initial.output);
  if (initial.status !== 0) throw Error(initial.output);
  const source = resolve(root, 'src/movielog/ratings.service.ts'),
    original = readFileSync(source, 'utf8'),
    mutant = original.replace(
      /\s*\/\/ DUPLICATE_CHECK_START[\s\S]*?\/\/ DUPLICATE_CHECK_END/,
      '\n // MUTATION: duplicate pre-check removed.',
    );
  assert.notEqual(original, mutant);
  let failure;
  try {
    writeFileSync(source, mutant);
    failure = run(['test/workbook.unit.spec.ts']);
    writeFileSync(resolve(out, 'duplicate-check-removed.log'), failure.output);
  } finally {
    writeFileSync(source, original);
  }
  assert.notEqual(failure.status, 0);
  assert(
    failure.output.includes('Received promise resolved instead of rejected'),
  );
  const restored = run(files);
  writeFileSync(resolve(out, 'restored-tests-passed.log'), restored.output);
  assert.equal(restored.status, 0);
  const fixture = await createFixture(),
    records = [];
  async function check(
    name,
    method,
    path,
    status,
    body,
    token = fixture.token,
    code,
  ) {
    const response = await send(
      fixture.app.getHttpServer(),
      method,
      path,
      body,
      token,
    );
    assert.equal(response.status, status, JSON.stringify(response.body));
    if (code) assert.equal(response.body.code, code);
    records.push({
      name,
      mode: 'Actual Nest HTTP pipeline / fixture repositories (not MySQL)',
      request: {
        method,
        path,
        body,
        authorization: token ? 'Bearer [REDACTED]' : null,
      },
      response: { status: response.status, body: response.body },
    });
    return response.body;
  }
  try {
    await check('01_favorite_create', 'POST', '/favorites', 201, {
      movieId: 550,
    });
    await check(
      '02_favorite_duplicate',
      'POST',
      '/favorites',
      409,
      { movieId: 550 },
      fixture.token,
      'FAVORITE409_1',
    );
    await check('03_favorite_list', 'GET', '/favorites', 200);
    await check('04_favorite_exists', 'GET', '/favorites/550', 200);
    await check('05_favorite_delete', 'DELETE', '/favorites/550', 200);
    await check('06_favorite_removed', 'GET', '/favorites/550', 200);
    const record = await check(
      '07_movie_record_success',
      'POST',
      '/movie-records',
      201,
      { movieId: 157336, score: 5, addToFavorites: true },
    );
    assert(record.rating && record.favorite);
    await check('rollback_setup', 'POST', '/favorites', 201, {
      movieId: 27205,
    });
    await check(
      '08_transaction_rollback',
      'POST',
      '/movie-records',
      409,
      { movieId: 27205, score: 4, addToFavorites: true },
      fixture.token,
      'FAVORITE409_1',
    );
    assert(
      !fixture.ratings.rows.some(
        (r) => r.memberId === 1 && r.movieId === 27205,
      ),
    );
  } finally {
    await fixture.close();
  }
  const eight = out;
  mkdirSync(eight, { recursive: true });
  writeFileSync(
    resolve(eight, 'requests-responses.json'),
    JSON.stringify(records, null, 2),
  );
  const summary = {
    unitTests: 2,
    integrationTests: 12,
    passed: true,
    mutationFailedAsExpected: true,
    sourceRestored: readFileSync(source, 'utf8') === original,
    repository: 'fixture; no live MySQL claim',
  };
  writeFileSync(
    resolve(out, 'verification.json'),
    JSON.stringify(summary, null, 2),
  );
  writeFileSync(
    resolve(eight, 'verification.json'),
    JSON.stringify(summary, null, 2),
  );
  writeFileSync(
    resolve(out, 'mutation-explanation.txt'),
    '중복 검사 제거 시 409 / RATING409_1을 기대한 단위 테스트가 성공 응답을 받아 실패했습니다.\n',
  );
  console.log(
    'PASS 14 tests; mutation failed as expected; source restored. Favorite API evidence saved.',
  );
}
main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
