import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-portainer-ce.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/**
 * A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. An app
 * of this plugin has the builder's .ddev/config.portainer-ce.yaml.
 */
function project(kind: 'portainer-ce' | 'drupal') {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'portainer-ce-plugin-'));
  const dir = path.join(root, 'dev', 'site1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: site1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind === 'portainer-ce') {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.portainer-ce.yaml'), 'web_environment:\n  - PORTAINER_URL=http://portainer:9000\n');
  }
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'site1', devDependencies: { 'webship-js': '^2.0.22' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plugin = path.join(scripts, 'plugins', 'portainer-ce');
  fs.mkdirSync(plugin, { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing/site.feature'), path.join(plugin, 'site.feature'));
  return { root, dir, scripts };
}

/**
 * Run bash with the plugin's functions sourced and `ddev` replaced by a recorder of its command lines, which plays
 * the app's API: a sign-in gives a token, the lists give the default accounts, the team and the environment. For each
 * request body file it records the file's mode and content (DDEV_STDIN), as the app would read it.
 */
function bash(script: string, env: Record<string, string> = {}) {
  const fake = [
    'ddev() {',
    '  echo "ddev $*" >> "${DDEV_LOG:-/dev/null}" ;',
    '  local body ; body="$(printf "%s" "$*" | sed -n "s#.*--data-binary @/var/www/html/\\([^ ]*\\).*#\\1#p")" ;',
    '  if [ -n "${body}" ] && [ -f "${body}" ] ; then stat -c %a "${body}" >> "${DDEV_STDIN:-/dev/null}" ; cat "${body}" >> "${DDEV_STDIN:-/dev/null}" ; fi ;',
    '  case "$*" in',
    '    *"/api/auth"*) echo \'{"jwt":"token"}\' ;;',
    '    *"-X GET"*"/api/users"*) echo \'[{"Id":1,"Username":"administrator","Role":1},{"Id":2,"Username":"user","Role":2}]\' ;;',
    '    *"-X GET"*"/api/teams/1/memberships"*) echo \'[{"UserID":2,"TeamID":1}]\' ;;',
    '    *"-X GET"*"/api/teams"*) echo \'[{"Id":1,"Name":"Operators"}]\' ;;',
    '    *"-X GET"*"/api/endpoints"*) echo \'[{"Id":1,"Name":"local"}]\' ;;',
    '    *"curl"*) echo \'{}\' ;;',
    '    *) if [ ! -t 0 ] ; then cat > /dev/null ; fi ;;',
    '  esac',
    '  return 0 ;',
    '}',
  ].join('\n');
  return spawnSync('bash', ['-c', `${fake}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('the default accounts: an administrator and a standard user, at example addresses, with a password the app accepts', () => {
  const r = bash('set_portainer-ce_users ; for u in "${users[@]}" ; do n="user_${u}_name" ; m="user_${u}_mail" ; p="user_${u}_password" ; g="user_${u}_role" ; echo "${!n}|${!m}|${!p}|${!g}" ; done');
  assert.strictEqual(r.status, 0, r.stderr);
  const rows = r.stdout.trim().split('\n').map((l) => l.split('|'));
  assert.deepStrictEqual(rows.map((x) => x[0]), ['administrator', 'user']);
  assert.deepStrictEqual(rows.map((x) => x[3]), ['administrator', 'standard']);
  for (const [name, mail, password] of rows) {
    assert.strictEqual(mail, `${name}@example.com`);
    assert.ok(password.length >= 12, 'the app asks for 12 characters at least');
  }
});

test('writing the accounts sends each password in a file only its owner reads, never on a command line', () => {
  const p = project('portainer-ce');
  const log = path.join(p.root, 'ddev.log');
  const stdin = path.join(p.root, 'stdin.log');
  const r = bash('set_portainer_ce_users ; add_portainer_ce_users', { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: log, DDEV_STDIN: stdin });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const recorded = fs.readFileSync(log, 'utf8');
  assert.doesNotMatch(recorded, /dD\.123123ddd/, 'no password on a command line');
  assert.doesNotMatch(r.stdout, /dD\.123123ddd/, 'no password in the output');
  assert.match(recorded, /-X PUT .*\/api\/users\/2/, 'the standard user gets its role and password back');
  assert.match(recorded, /-X PUT .*\/api\/endpoints\/1/, 'the team may use the environment');
  const lines = fs.readFileSync(stdin, 'utf8').split('\n').filter(Boolean);
  const modes = lines.filter((l) => /^\d{3}$/.test(l));
  assert.ok(modes.length >= 2 && modes.every((m) => m === '600'), `every body file is the owner's only: ${modes}`);
  assert.ok(lines.some((l) => l.includes('"NewPassword": "dD.123123ddd"')), 'the password travels in a body file');
  for (const f of fs.readdirSync(path.join(p.dir, '.ddev'))) assert.doesNotMatch(f, /^\.portainer-ce-/, `${f} is gone after`);
});

test('cancelling the default accounts removes the standard user and keeps the first administrator, by the name with its dash', () => {
  const p = project('portainer-ce');
  const log = path.join(p.root, 'ddev.log');
  const r = bash('set_portainer-ce_users ; distribution_name=portainer-ce ; declare -f cancel_${distribution_name}_users > /dev/null && cancel_${distribution_name}_users', { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: log });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const recorded = fs.readFileSync(log, 'utf8');
  assert.match(recorded, /-X DELETE .*\/api\/users\/2/);
  assert.doesNotMatch(recorded, /-X DELETE .*\/api\/users\/1/);
  assert.match(r.stdout, /administrator: kept/);
  assert.doesNotMatch(recorded, /dD\.123123ddd/);
});

test('the builder refuses a bad name before it changes anything', () => {
  const p = project('portainer-ce');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', DDEV_LOG: path.join(p.root, 'ddev.log') };
  const fn = 'trim_project_name() { : ; } ; drop_database() { echo dropped ; } ; ddev_nodejs_version() { echo 24 ; } ; ddev_up() { : ; } ;';
  const name = bash(`${fn} portainer_ce_build`, { ...env, PROJECT_NAME: 'My_Site' });
  assert.notStrictEqual(name.status, 0);
  assert.match(name.stdout, /must be small letters, digits and dashes/);
  assert.doesNotMatch(name.stdout, /dropped/, 'nothing was dropped');
});

test('the project files: the app and an engine of its own, nginx in front, the claim', () => {
  const p = project('portainer-ce');
  const r = bash(`portainer_ce_write_ddev_config "${p.dir}"`);
  assert.strictEqual(r.status, 0, r.stderr);
  const compose = fs.readFileSync(path.join(p.dir, '.ddev', 'docker-compose.portainer-ce.yaml'), 'utf8');
  assert.match(compose, /image: docker:29\.10\.2-dind/);
  assert.match(compose, /image: portainer\/portainer-ce:2\.45\.6/);
  assert.match(compose, /container_name: ddev-\$\{DDEV_SITENAME\}-engine/, 'the compose variable is written for the container tool, not expanded');
  assert.doesNotMatch(compose, /docker\.sock:/, 'no socket is mounted');
  assert.match(fs.readFileSync(path.join(p.dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8'), /proxy_pass \$app;/);
  assert.ok(fs.existsSync(path.join(p.dir, '.ddev', 'config.portainer-ce.yaml')));
});

test('the testing hook adds the pack, the tags and the users registry, once', () => {
  const p = project('portainer-ce');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const first = bash(`testing_configure_portainer_ce "${p.dir}"`, env);
  assert.strictEqual(first.status, 0, first.stderr + first.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/portainer-ce-steps'], '^2.0.0');
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(cucumber, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/portainer-ce-steps\/tests\/step-definitions\/\*\*\/\*\.js',/, 'the pack after webship-js');
  assert.match(cucumber, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail',/);
  assert.match(cucumber, /administrator: \{ username: 'administrator', password: 'dD\.123123ddd' \},/, 'the handle, with the username the sign-in page asks for');
  assert.match(cucumber, /user: \{ username: 'user', password: 'dD\.123123ddd' \},/);
  assert.match(cucumber, /process\.env\.LAUNCH_URL \|\| 'https:\/\/site1\.ddev\.site'/, 'the address of the app');
  const feature = fs.readFileSync(path.join(p.dir, 'tests', 'features', 'site.feature'), 'utf8');
  assert.match(feature, /Given I log in as "user"/, 'a first feature');
  assert.match(first.stdout, /the default accounts sign in/);
  // A second run adds nothing and resets nothing.
  const again = bash(`testing_configure_portainer_ce "${p.dir}"`, env);
  assert.strictEqual(again.status, 0, again.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), cucumber, 'the second run changes nothing in cucumber.js');
});

test('the testing hook leaves a project of another platform alone', () => {
  const p = project('drupal');
  const r = bash(`testing_configure_portainer_ce "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), SCAFFOLD);
  assert.strictEqual(r.stdout, '');
});
