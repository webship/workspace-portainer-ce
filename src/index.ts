/**
 * Portainer CE for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the CLI tool in the sites
 * folders, their functions and argparse under core/scripts/plugins/portainer-ce/ (with the first feature of an app),
 * and its AI items (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill in AI Skills,
 * the command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn for it: the builder is in
 * the Build list because it is a cmd-*-project.sh, the row menus are the core's, the AI items are listed like any
 * other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/**
 * The plugin's name. A Portainer CE app is a DDEV project of type php (nginx in front of the app): the plugin claims
 * it with .ddev/config.portainer-ce.yaml, and the core's tools call its functions under portainer-ce.
 */
export const PLATFORM = 'portainer-ce';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-portainer-ce-project.sh', 'cmd-tools-portainer-ce-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['portainer-ce-site-builder', 'portainer-ce-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['portainer-ce-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['portainer-ce-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['portainer-ce-build-and-test', 'portainer-ce-scenarios-for-an-area'];

/** What the assistant is told about Portainer CE in this workspace. */
export function assistantContext(): string {
  return [
    'Portainer CE (a plugin, @webship.co/workspace-portainer-ce): a container-management app is built with',
    '`bash cmd-portainer-ce-project.sh <name> --install --add-users` from a sites folder (dev, test, sandboxes, demos):',
    'a DDEV project of type php with no database container, whose nginx sends https://<name>.ddev.site to the app (the official portainer/portainer-ce image, an LTS release),',
    'which manages a Docker engine of the project\'s own (Docker in Docker, the service "engine", its one environment named "local"); the host\'s Docker socket is never mounted, and each container is capped at 1 GB.',
    'The builder makes the first administrator at once (the app shuts itself down when nobody does within five minutes).',
    '`--install` puts the test content of the step pack @webship-js/portainer-ce-steps in the engine (the images alpine:3.21 and webship-idle:1.0, the containers webship-web and webship-worker, the volume webship-data, the network webship-net);',
    '`--add-users` makes the accounts administrator (an administrator) and user (a standard user in the team Operators, which may use the environment local), with the workspace\'s shared password.',
    '`bash cmd-tools-portainer-ce-cli.sh <name>` says what the app is; `--docker <args>` runs the docker CLI on the project\'s own engine,',
    '`--restart` restarts the project, `--logs` shows the app\'s log,',
    '`--counts` says what the app and its engine hold, `--add-users` and `--cancel-users` manage the default accounts.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the Portainer CE step pack; `--run` runs the suite.',
    `For Portainer CE work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <site>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Only the open-source Community Edition: never a licence key, a trial, a Business feature or a sign-in to any vendor service.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
