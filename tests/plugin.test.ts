import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';

import { register, assistantContext, PLATFORM, COMMANDS, AGENTS } from '../src/index';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const manifest = JSON.parse(read('package.json')).workspacePlugin;

test('the manifest names the platform, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  const files: string[] = JSON.parse(read('package.json')).files;
  for (const f of named) assert.ok(files.includes(f.split('/')[0]), `${f} is published with the package`);
  // The machine files land side by side in core/scripts/plugins/portainer-ce/: no two may share a name.
  const names = manifest.scripts.machine.map((f: string) => path.basename(f));
  assert.strictEqual(new Set(names).size, names.length, 'the machine files have names of their own');
  assert.deepStrictEqual(names, ['site.feature'], 'the first feature of an app goes beside the functions');
});

test('every command finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/portainer-ce\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    assert.match(src, /^distribution_name="portainer-ce";$/m, `${f}: the user list of the core's tools is portainer-ce`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(read('scripts/functions/fun-portainer-ce.sh'), new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-portainer-ce-project.sh'), /^# workspace-name: Portainer CE/m, 'the builder carries the name the Build list shows');
  assert.doesNotMatch(read('commands/cmd-tools-portainer-ce-cli.sh'), /^# workspace-name:/m, 'a tool is not a builder');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

test('the claim file is the plugin\'s own name, and is a real overlay of the container tool', () => {
  const src = read('scripts/functions/fun-portainer-ce.sh');
  assert.match(src, /\.ddev\/config\.portainer-ce\.yaml/, 'the file the core reads as the plugin\'s claim (#490): config.<plugin>.yaml');
  assert.match(src, /^web_environment:\n  - PORTAINER_URL=http:\/\/portainer:9000$/m, 'the claim tells the web container where the app answers');
  assert.match(src, /^function set_portainer_ce_users\(\) \{/m, 'the claim names a plugin with a user list: set_<plugin>_users');
  assert.match(src, /^function set_portainer-ce_users\(\) \{ set_portainer_ce_users "\$@" ; \}$/m, 'and under the plugin\'s own name, with its dash');
});

test('the app manages an engine of its own, never the host\'s, and every container is capped', () => {
  const src = read('scripts/functions/fun-portainer-ce.sh');
  assert.doesNotMatch(src, /\/var\/run\/docker\.sock:/, 'the host\'s Docker socket is never mounted');
  assert.match(src, /image: docker:\$\{PORTAINER_CE_ENGINE_VERSION\}-dind/, 'the engine is Docker in Docker');
  assert.match(src, /command: \["-H", "tcp:\/\/engine:2375"\]/, 'the app\'s one environment is the project\'s engine');
  assert.match(src, /image: portainer\/portainer-ce:\$\{PORTAINER_CE_VERSION\}/, 'the official image of the Community Edition');
  assert.strictEqual((src.match(/mem_limit: 1g/g) || []).length, 3, 'web, engine and the app are each capped at 1 GB');
  assert.doesNotMatch(src, /\n\s+ports:/, 'nothing is published on the host: the router reaches the app through the web container');
});

test('the functions carry the names the core\'s tools look for, and keep secrets off command lines', () => {
  const src = read('scripts/functions/fun-portainer-ce.sh');
  for (const fn of ['set_portainer_ce_users', 'add_portainer_ce_users', 'cancel_portainer_ce_users', 'testing_configure_portainer_ce', 'portainer_ce_build', 'portainer_ce_cli_tool']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined`);
  }
  for (const fn of ['add_portainer-ce_users', 'cancel_portainer-ce_users', 'testing_configure_portainer-ce']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined under the plugin's name`);
  }
  assert.match(src, /--project-type=php --docroot=public --webserver-type=nginx-fpm/, 'nginx in the web container, in front of the app');
  assert.match(src, /--nodejs-version=\$\(ddev_nodejs_version\)/, 'the project carries the Node.js of the workspace rule');
  assert.match(src, /--omit-containers=db/, 'no database container');
  assert.match(src, /X-Setup-Token: \\1/, 'the first administrator is made with the setup token the app logs');
  assert.match(src, /EnableTelemetry": False/, 'the app\'s anonymous statistics are off');
  assert.match(src, /os\.environ\["PORTAINER_CE_PASSWORD"\]/, 'a password goes in through the environment into a file only its owner reads');
  assert.doesNotMatch(src, /--data '\{/, 'no JSON body with a password on a command line');
  assert.match(src, /portainer_ce_engine "docker \$\{DOCKER\}"/, 'the docker CLI runs on the project\'s own engine');
  assert.doesNotMatch(src, /ddev stop -y/, 'ddev stop takes no -y');
});

test('the help of --docker says how to give options alone, and shows a command', () => {
  assert.match(read('scripts/args/arg-portainer-ce-cli.sh'), /A value that starts with a dash is joined to the flag with =\. Example: --docker "ps -a"/);
  assert.ok(read('README.md').includes('--docker "ps -a"'), 'the README shows it');
  assert.ok(read('ai/agents/portainer-ce-site-builder.md').includes('--docker "ps -a"'), 'the site-builder agent shows it');
});

test('each agent is a definition the AI Agents folder can list: named after its file, described, on the fable model', () => {
  for (const f of manifest.ai.agents) {
    const src = read(f);
    const head = src.split('\n---\n')[0];
    assert.match(head, /^---\n/, `${f} opens with frontmatter`);
    assert.match(head, new RegExp(`^name: ${path.basename(f, '.md')}$`, 'm'));
    assert.match(head, /^description: .{80,}$/m, `${f} says when to use it`);
    assert.match(head, /^model: fable$/m);
    assert.match(head, /^tools:\n(  - \S+\n?)+/m);
    assert.match(src, /cmd-tools-testing\.sh|cmd-portainer-ce-project\.sh/, `${f} names the plugin's commands`);
  }
  const tester = read('ai/agents/portainer-ce-tester.md');
  assert.match(tester, /Never create or delete an account in a suite/);
  assert.match(tester, /No platform name in a step phrase/);
  assert.match(tester, /Playwright MCP browser first/);
});

test('register() adds the assistant context and nothing else', () => {
  const calls: string[] = [];
  const api: any = { name: 'portainer-ce', addAssistantContext: (fn: () => string) => calls.push(fn()) };
  register(api);
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(calls[0], assistantContext());
  for (const c of COMMANDS) assert.ok(calls[0].includes(c), `the assistant is told about ${c}`);
  for (const a of AGENTS) assert.ok(calls[0].includes(a), `the assistant is told about ${a}`);
});

test('the docs say container-based, name only what ships, and carry no personal value', () => {
  const docs = ['README.md', ...manifest.ai.agents, 'scripts/functions/fun-portainer-ce.sh'];
  for (const f of docs) {
    const src = read(f);
    assert.doesNotMatch(src, /DDEV-only/i, `${f}: the workspace is container-based, DDEV by default`);
    assert.doesNotMatch(src, /\/home\/(?!YOUR_USER)[a-z]/, `${f} carries no personal path`);
    const mails = src.match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}/g) || [];
    for (const m of mails) assert.match(m, /@example\.(com|org)$/, `${f}: ${m} is not an example address`);
  }
  for (const c of COMMANDS) assert.ok(read('README.md').includes(c), `the README lists ${c}`);
});
