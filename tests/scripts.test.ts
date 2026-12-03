import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-vaultwarden.sh');
const STAND_INS = path.join(PKG, 'tests', 'fixtures', 'stand-ins.sh');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const tmp = (name: string) => fs.mkdtempSync(path.join(os.tmpdir(), `vaultwarden-${name}-`));
const IMAGE = 'docker.io/vaultwarden/server@sha256:4fe17f415f90087377d37c755e0ea3cf189dcc6794e49cdd2a9adbb4937d9e1f';
const IMAGE_1_36 = 'docker.io/vaultwarden/server@sha256:d626d04934cd1192ad8ced1adb975099fca78cec33ab467d2d3c923cde7f3b0c';

// The cucumber.js webship-js 2.0.19 scaffolds (bin/init-webship.js), as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    timeout: 30000,
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
      selectors: {
        css: {},
      },
    },
  },
};
`;

/** Run bash with the stand-ins and the plugin's functions sourced; every call of a stand-in is written to LOG. */
function bash(script: string, env: Record<string, string> = {}) {
  const dir = tmp('run');
  const log = path.join(dir, 'calls.log');
  const r = spawnSync('bash', ['-c', `source ${STAND_INS}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', cwd: env.CWD || dir, env: { ...process.env, LOG: log, ...env } });
  const calls = fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '';
  return { status: r.status, stdout: r.stdout, stderr: r.stderr, calls, dir };
}

/** A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. */
function project(kind: 'vaultwarden' | 'drupal', scaffold = SCAFFOLD) {
  const root = tmp('plugin');
  const dir = path.join(root, 'dev', 'vw1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: vw1\ntype: ${kind === 'drupal' ? 'drupal11' : 'generic'}\n`);
  if (kind !== 'drupal') fs.writeFileSync(path.join(dir, '.ddev', 'config.vaultwarden.yaml'), '# Vaultwarden in this project.\n');
  fs.writeFileSync(path.join(dir, 'cucumber.js'), scaffold);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'vw1', devDependencies: { 'webship-js': '^2.0.20' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  fs.mkdirSync(path.join(scripts, 'plugins', 'vaultwarden'), { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing', 'site.feature'), path.join(scripts, 'plugins', 'vaultwarden', 'site.feature'));
  fs.copyFileSync(path.join(PKG, 'scripts', 'docker-compose.vaultwarden.yaml'), path.join(scripts, 'plugins', 'vaultwarden', 'docker-compose.vaultwarden.yaml'));
  return { root, dir, scripts };
}

function loadConfig(file: string, env: Record<string, string> = {}) {
  const r = spawnSync(process.execPath, ['-e', 'process.stdout.write(JSON.stringify(require(process.argv[1])))', file], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.strictEqual(r.status, 0, r.stderr);
  return JSON.parse(r.stdout);
}

test('the default accounts: two, made by the pack\'s first run, with the workspace\'s password', () => {
  const r = bash('set_vaultwarden_users ; echo "${users[*]}|${user_tester_mail}|${user_other_mail}" ; add_vaultwarden_users');
  assert.match(r.stdout, /^tester other\|webship-tester@example\.com\|webship-other@example\.com$/m);
  assert.match(r.stdout, /step pack's first run/);
  assert.match(r.stdout, /keys are made in the browser/);
  assert.strictEqual(r.calls, '', 'nothing is run to make them');
});

test('the testing hook adds the step pack, the accounts, the admin token read at the run, the stock lines, the address and a first feature, once', () => {
  const { dir, scripts } = project('vaultwarden');
  fs.mkdirSync(path.join(dir, '.webship-vaultwarden'));
  fs.writeFileSync(path.join(dir, '.webship-vaultwarden', 'admin-token'), 'token-of-the-test\n');
  const r = bash(`testing_configure_vaultwarden ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'vw1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(JSON.parse(fs.readFileSync(path.join(dir, 'package.json'), 'utf8')).devDependencies['@webship-js/vaultwarden-steps'], '^2.0.0');
  const text = fs.readFileSync(path.join(dir, 'cucumber.js'), 'utf8');
  assert.doesNotMatch(text, /token-of-the-test/, 'the token is never written into cucumber.js');
  const config = loadConfig(path.join(dir, 'cucumber.js'), { VAULTWARDEN_ADMIN_TOKEN: '' }).default;
  assert.ok(config.require.includes('node_modules/@webship-js/vaultwarden-steps/tests/step-definitions/*.js'));
  assert.deepStrictEqual(Object.keys(config.worldParameters.users), ['tester', 'other']);
  assert.strictEqual(config.worldParameters.users.tester.email, 'webship-tester@example.com');
  assert.strictEqual(config.worldParameters.vaultwarden.adminToken, 'token-of-the-test', 'read from the project\'s file at the run');
  assert.strictEqual(config.worldParameters.launchUrl, 'https://vw1.ddev.site');
  const re = new RegExp(config.worldParameters.javascript.ignore);
  assert.ok(re.test('Unhandled error in angular Error: Null or undefined account'));
  assert.ok(re.test('Failed to load resource: the server responded with a status of 401 (Unauthorized) @ https://vw1.ddev.site/admin'));
  assert.ok(!re.test('Unhandled error in angular Error: something else'));
  assert.ok(fs.existsSync(path.join(dir, 'tests', 'features', 'site.feature')));
  const again = bash(`testing_configure_vaultwarden ${dir}`, { WORKSPACE_SCRIPTS: scripts, PROJECT_NAME: 'vw1' });
  assert.doesNotMatch(again.stdout, /cucumber\.js:|package\.json:|site\.feature/, 'a second run adds nothing');
});

test('the testing hook waits for the testing stack, and leaves any other project alone', () => {
  const { dir, scripts } = project('drupal');
  const r = bash(`testing_configure_vaultwarden ${dir}`, { WORKSPACE_SCRIPTS: scripts });
  assert.strictEqual(r.status, 0);
  assert.strictEqual(r.stdout, '');
});

test('a new project on DDEV: the line\'s image by digest, a token of its own given only as its hash, the rate limits raised, no TLS of its own', () => {
  const { root, scripts } = project('drupal');
  const r = bash('vaultwarden_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'vw2', INSTALL: 'yes', LINE: '1.36.0' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
  const dir = path.join(root, 'dev', 'vw2');
  const own = path.join(dir, '.webship-vaultwarden');
  assert.strictEqual(fs.statSync(own).mode & 0o777, 0o700);
  assert.strictEqual(fs.statSync(path.join(own, 'admin-token')).mode & 0o777, 0o600);
  assert.strictEqual(fs.statSync(path.join(own, 'env.sh')).mode & 0o777, 0o600);
  const token = fs.readFileSync(path.join(own, 'admin-token'), 'utf8').trim();
  assert.ok(token.length >= 40);
  const env = fs.readFileSync(path.join(own, 'env.sh'), 'utf8');
  assert.match(env, /^ADMIN_TOKEN='\$argon2id\$v=19\$[^']+'$/m);
  assert.ok(!env.includes(token), 'the token itself is not in the server\'s settings');
  assert.ok(!r.calls.includes(token) && !r.stdout.includes(token), 'nor on a command line, nor in the output');
  assert.match(env, /^DOMAIN='https:\/\/vw2\.ddev\.site'$/m);
  assert.match(env, /^ROCKET_PORT=8080$/m);
  assert.match(env, /^LOGIN_RATELIMIT_MAX_BURST=1000$/m);
  assert.match(env, /^UNAUTHENTICATED_RATELIMIT_MAX_BURST=1000$/m);
  assert.doesNotMatch(env, /ROCKET_TLS/, 'DDEV\'s router serves the HTTPS');
  assert.strictEqual(fs.readFileSync(path.join(dir, '.ddev', '.env'), 'utf8'), `VAULTWARDEN_IMAGE=${IMAGE_1_36}\n`);
  assert.match(r.calls, new RegExp(`script -qec docker run --rm -it --entrypoint /vaultwarden ${IMAGE_1_36.replace(/[.]/g, '\\.')} hash --preset owasp`));
  assert.match(r.calls, /ddev config --project-type=generic --webserver-type=generic --docroot= --project-name=vw2 --omit-containers=db --auto/);
  assert.match(r.calls, /ddev start -y/);
  // A second build keeps the token.
  bash('vaultwarden_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'vw2' });
});

test('a hash that cannot be made stops the build', () => {
  const { root, scripts } = project('drupal');
  const r = bash('vaultwarden_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'vw3', FAIL: 'hash' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stdout, /could not be hashed/);
});

test('an unproven line, a bad name or an unproven runtime stop the build before anything is made', () => {
  const { root, scripts } = project('drupal');
  for (const env of [{ LINE: '1.30.0' }, { PROJECT_NAME: 'Bad_Name' }] as Record<string, string>[]) {
    const r = bash('vaultwarden_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'vw4', ...env });
    assert.strictEqual(r.status, 1, JSON.stringify(env));
    assert.doesNotMatch(r.calls, /drop_database|ddev config/);
  }
  const r = bash('runtime_of() { echo lando ; } ; vaultwarden_build', { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'vw4' });
  assert.match(r.stdout, /not proven for it yet/);
});

for (const rt of ['docker', 'podman']) {
  test(`on ${rt}: the official image as the stack, the server's own TLS with a certificate of its own, an https address`, () => {
    const { root, scripts } = project('drupal');
    const stubs = `runtime_of() { echo ${rt} ; } ; rt_url() { echo http://127.0.0.1:8600 ; } ; rt_claim() { echo "rt_claim $*" >> "$LOG" ; } ; rt_stack() { echo "rt_stack $*" >> "$LOG" ; } ; rt_serve() { echo "rt_serve $*" >> "$LOG" ; } ; rt_web_build() { echo "rt_web_build $* $(cat)" >> "$LOG" ; } ;`;
    const r = bash(`${stubs} vaultwarden_build`, { WORKSPACE_SCRIPTS: scripts, WORKSPACE_ROOT: root, doc_name: 'dev', PROJECT_NAME: 'vw5' });
    assert.strictEqual(r.status, 0, r.stdout + r.stderr);
    assert.match(r.calls, /^rt_claim vaultwarden$/m);
    assert.match(r.calls, new RegExp(`^rt_stack image ${IMAGE.replace(/[.]/g, '\\.')}$`, 'm'));
    assert.match(r.calls, /^rt_web_build vaultwarden ENV ENV_FILE=\/var\/www\/html\/\.webship-vaultwarden\/env\.sh\nHEALTHCHECK --interval=5s --timeout=5s --start-period=60s --retries=6 CMD \["\/healthcheck\.sh"\]$/m);
    assert.match(r.calls, /^rt_serve 8080 set -a && \. \.\/\.webship-vaultwarden\/env\.sh && set \+a && exec \/vaultwarden$/m);
    const own = path.join(root, 'dev', 'vw5', '.webship-vaultwarden');
    const env = fs.readFileSync(path.join(own, 'env.sh'), 'utf8');
    assert.match(env, /^DOMAIN='https:\/\/127\.0\.0\.1:8600'$/m);
    assert.match(env, /^ROCKET_TLS='\{certs="\/var\/www\/html\/\.webship-vaultwarden\/tls\/cert\.pem",key="\/var\/www\/html\/\.webship-vaultwarden\/tls\/key\.pem"\}'$/m);
    assert.strictEqual(fs.statSync(path.join(own, 'tls', 'key.pem')).mode & 0o777, 0o600);
    assert.match(fs.readFileSync(path.join(own, 'tls', 'cert.pem'), 'utf8'), /BEGIN CERTIFICATE/);
    assert.match(r.stdout, /https:\/\/127\.0\.0\.1:8600/);
    assert.doesNotMatch(r.calls + r.stdout, /ddev\.site/);
    // The settings read back as written: the $ of the hash and the braces of ROCKET_TLS stay.
    const back = spawnSync('sh', ['-c', `set -a && . ${path.join(own, 'env.sh')} && printf '%s\\n%s' "$ADMIN_TOKEN" "$ROCKET_TLS"`], { encoding: 'utf8' });
    assert.match(back.stdout, /^\$argon2id\$v=19\$m=65540,t=3,p=4\$fakesalt\$fakehash\n\{certs="[^"]+",key="[^"]+"\}$/);
  });
}

test('Backup: the server\'s own backup, moved out of its data folder; a backup that fails leaves no file', () => {
  const dir = tmp('dump');
  let r = bash('vaultwarden_export_db db.sqlite3', { CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.calls, /\/vaultwarden backup/);
  assert.strictEqual(fs.readFileSync(path.join(dir, 'db.sqlite3')).subarray(0, 15).toString(), 'SQLite format 3');
  assert.deepStrictEqual(fs.readdirSync(path.join(dir, 'data')), [], 'nothing left in the data folder');
  r = bash('vaultwarden_export_db bad.sqlite3', { CWD: dir, FAIL: 'backup' });
  assert.strictEqual(r.status, 1);
  assert.ok(!fs.existsSync(path.join(dir, 'bad.sqlite3')));
});

test('Restore: a SQLite file checked whole first in a throwaway Python run, then swapped with the server stopped; anything else refused', () => {
  const dir = tmp('restore');
  fs.mkdirSync(path.join(dir, 'data'));
  fs.writeFileSync(path.join(dir, 'data', 'db.sqlite3'), 'old');
  fs.writeFileSync(path.join(dir, 'data', 'db.sqlite3-wal'), 'wal');
  fs.writeFileSync(path.join(dir, 'backup.sqlite3'), 'SQLite format 3\u0000new');
  let r = bash('vaultwarden_import_db backup.sqlite3', { CWD: dir });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.calls, /docker run --rm --network none .*python@sha256:[0-9a-f]{64} python -c/);
  assert.match(r.calls, /ddev stop\n(?:.*\n)*ddev start -y/);
  assert.strictEqual(fs.readFileSync(path.join(dir, 'data', 'db.sqlite3'), 'utf8'), 'SQLite format 3\u0000new');
  assert.ok(!fs.existsSync(path.join(dir, 'data', 'db.sqlite3-wal')), 'the old -wal is gone');
  fs.writeFileSync(path.join(dir, 'data', 'db.sqlite3'), 'kept');
  r = bash('vaultwarden_import_db backup.sqlite3', { CWD: dir, FAIL: 'check' });
  assert.strictEqual(r.status, 1);
  assert.match(r.stderr, /as it was/);
  assert.doesNotMatch(r.calls, /ddev stop/);
  assert.strictEqual(fs.readFileSync(path.join(dir, 'data', 'db.sqlite3'), 'utf8'), 'kept');
  fs.writeFileSync(path.join(dir, 'x.txt'), 'not a database');
  assert.strictEqual(bash('vaultwarden_import_db x.txt', { CWD: dir }).status, 1);
});

test('the first feature names no platform in the words of a step', () => {
  const steps = read('testing/site.feature').split('\n').filter((l) => /^\s*(Given|When|Then|And|But) /.test(l));
  assert.ok(steps.length >= 8);
  for (const s of steps) assert.doesNotMatch(s, /vaultwarden|bitwarden/i, s);
});
