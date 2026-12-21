# @webship.co/workspace-portainer-ce

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-portainer-ce) · [GitHub](https://github.com/webship/workspace-portainer-ce) · [Issues](https://github.com/webship/workspace-portainer-ce/issues) · [Releases](https://github.com/webship/workspace-portainer-ce/releases) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Portainer CE for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that makes a real
Portainer CE container-management app in containers (the Community Edition from its official image, managing a
Docker engine of the project's own, never the machine's), the test content of the step pack in that engine, a tool
that runs the docker CLI on that engine, a restart, the log and the accounts, the default accounts in their roles, the
[Portainer CE step pack](https://github.com/webship/portainer-ce-steps) wired into the workspace's testing setup, and
its AI items (two agents, a skill, a command and two prompts), each listed in the workspace folder of its kind.

The workspace is container-based (DDEV by default): an app is a row like any other, so the row menus the core draws
(start, stop, launch, clone, remove, tests) work on it unchanged. The plugin claims its apps with a file of its own
(`.ddev/config.portainer-ce.yaml`), so the Tests menu of the row offers the plugin's test users (see
[The default accounts](#the-default-accounts)).

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-portainer-ce --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate portainer-ce --with-needs                        # plugins.portainer-ce in settings.yml
bash core/scripts/plugins.sh --install portainer-ce                                      # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure portainer-ce                                    # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require portainer-ce --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is idempotent.
`--uninstall` removes what it placed; an AI item you edited stays. `--remove portainer-ce` then takes the package out of
the dashboard.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-portainer-ce-project.sh`, `cmd-tools-portainer-ce-cli.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `portainer-ce-site-builder`, `portainer-ce-tester` | `ai-agents/` |
| The skill `portainer-ce-scenarios` | `ai-skills/` |
| The command `/portainer-ce-test` | `ai-commands/` |
| The prompts `portainer-ce-build-and-test`, `portainer-ce-scenarios-for-an-area` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh` and the Users tools this plugin's hooks answer to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate portainer-ce --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install portainer-ce
```

Everything the builder runs for an app runs in containers, through the container tool the workspace already needs:
the app and its engine are services of the project, and every call to the app's API runs in the web container. The
plugin asks for no command of its own on the machine. Its apps run on DDEV, the workspace's default runtime; the
builder does not offer the other runtimes of the workspace yet.

An app is three containers, each capped at 1 GB: the web container (nginx in front of the app), `portainer` (the app,
about 25 MB at rest) and `engine` (a Docker engine in Docker, about 70 MB with the test content). The engine needs a
privileged container, as Docker in Docker always does; it is reached on the project's network only, and nothing is
published on the machine.

## The engine is the project's own

The app manages one environment, `local`: the `engine` service of the project (`tcp://engine:2375`, on the project's
network only). **The machine's Docker socket is never mounted**, into the app or anywhere else, so nothing a person or
a test does in the app can touch a container, an image or a volume of the machine. The engine's data and the app's
data are volumes of the project, removed with it.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-portainer-ce-project.sh` | The builder, in the Build list as **Portainer CE (a container-management app, with its own Docker engine)**, installed into every sites folder |
| `commands/cmd-tools-portainer-ce-cli.sh` | The run of an app: what it is, the docker CLI on its engine, a restart, its log, what it holds, the default accounts |
| `scripts/functions/fun-portainer-ce.sh` | The bash functions behind both, sourced by bootstrap once installed; the names the core's tools look for (`set_portainer_ce_users`, `add_portainer_ce_users`, `cancel_portainer_ce_users`, `testing_configure_portainer_ce`, each also under the plugin's name with its dash) |
| `scripts/args/arg-portainer-ce.sh`, `arg-portainer-ce-cli.sh` | Their argparse; the Build form draws the builder's flags from the first |
| `testing/site.feature` | The first feature an app gets when testing is set up |
| `ai/agents/portainer-ce-site-builder.md` | The agent that builds and maintains apps with these commands |
| `ai/agents/portainer-ce-tester.md` | The agent that writes and runs scenarios with the step pack |
| `ai/skills/portainer-ce-scenarios/` | The skill: the step pack's phrases by area, the traps found on a real app, four example features |
| `ai/commands/portainer-ce-test.md` | The slash command `/portainer-ce-test <site>`: set up, match every step, run, report |
| `ai/prompts/portainer-ce-build-and-test.md`, `portainer-ce-scenarios-for-an-area.md` | Two prompts: whole launch commands for a new session |
| `src/index.ts` | `register(api)`: what the assistant is told about Portainer CE here |
| `features/portainer-ce.feature` | Scenarios for the dashboard's own browser suite |

The `workspacePlugin` block in `package.json` is the manifest the installer reads.

## What is different from a CMS

| | WordPress (the reference) | Portainer CE |
| --- | --- | --- |
| Project | `--project-type=wordpress` | `--project-type=php --webserver-type=nginx-fpm`, no database container; nginx sends every request to the app |
| Recognised by | The DDEV project type | The file `.ddev/config.portainer-ce.yaml`, the plugin's claim on the project (it tells the web container where the app answers) |
| Getting the code | `wp core download` | The official image `portainer/portainer-ce` at an LTS release (2.45.6), and `docker:29.10.2-dind` for the engine (`PORTAINER_CE_VERSION` and `PORTAINER_CE_ENGINE_VERSION` change them) |
| Install | `wp core install` | The first administrator through the app's first-run API, with the setup token the app writes in its log (read into a file, never printed), at once: the app shuts itself down when nobody makes one within five minutes; anonymous statistics off |
| Database | MariaDB | None: the app keeps its data in a volume of the project |
| Accounts | WP-CLI | The app's own API, each request body in a file only its owner reads (never on a command line) |
| Removing it | `ddev delete` | The same; the engine's and the app's volumes go with it |
| Tests menu of the row | Reads the project type | The plugin's claim: the core offers the plugin's test users (`portainer-ce`) |

No public domain and no account anywhere: the app answers at `https://<name>.ddev.site` through the container tool's
router. Portainer CE is under the zlib licence; no licence key, trial or Business feature is used.

## Users and roles

| User | Role | What they can do |
| --- | --- | --- |
| `administrator` | Administrator | Everything: the environment, users, teams, settings |
| `user` | Standard user, in the team `Operators` | Use the environment `local` (the team may); no administration pages |

## The commands

Run them from a sites folder. `--help` is safe on both.

### Build an app

```bash
cd ~/workspace/dev
bash cmd-portainer-ce-project.sh portainercesite --install --add-users   # the test content and the accounts
bash cmd-portainer-ce-project.sh portainercebare                         # the app and an empty engine
```

| Flag | What it does |
| --- | --- |
| `--install` | The test content of the step pack in the engine: the images `alpine:3.21` and `webship-idle:1.0` (made from it, its command sleeps), the containers `webship-web` (running) and `webship-worker` (exited), the volume `webship-data`, the network `webship-net` |
| `--add-users` | The accounts administrator and user, the team Operators and its access to the environment |
| `--launch` | Open the app when it is ready |

The app answers at `https://portainercesite.ddev.site`. A project of the same name is deleted first. The first build
pulls the two images (about 160 MB); a build after that takes about a minute.

### Work on an app

```bash
bash cmd-tools-portainer-ce-cli.sh portainercesite                       # release, engine, what it holds
bash cmd-tools-portainer-ce-cli.sh portainercesite --docker "ps -a"      # the docker CLI on the project's own engine
bash cmd-tools-portainer-ce-cli.sh portainercesite --restart             # the project's containers restarted
bash cmd-tools-portainer-ce-cli.sh portainercesite --logs                # the end of the app's log
bash cmd-tools-portainer-ce-cli.sh portainercesite --counts              # accounts, teams, stacks, containers, images, volumes, networks
bash cmd-tools-portainer-ce-cli.sh portainercesite --add-users           # the default accounts again
bash cmd-tools-portainer-ce-cli.sh portainercesite --cancel-users        # remove them (the first administrator stays)
```

A value of `--docker` that starts with a dash is joined to the flag with `=`, or the tool takes it for an option of
its own.

### The default accounts

| Account | Username (what the sign-in page asks for) | Role | Handle in the tests |
| --- | --- | --- | --- |
| `administrator` | administrator | Administrator: everything | `administrator` |
| `user` | user | Standard user in the team Operators | `user` |

Each account has the password of the workspace's other default lists (the app asks for twelve characters at least).
They are written through the app's own API, each request body in a file only its owner reads. **Cancel** removes the
standard user; the first administrator stays, as the app needs one. They are for local apps and for tests.

The row's Tests menu offers **Add the test users** and **Cancel the test users** for an app this plugin claims: they
run the same list as

```bash
bash cmd-tools-add-users.sh portainercesite portainer-ce       # the core's tool, with the plugin's list
bash cmd-tools-cancel-users.sh portainercesite portainer-ce
```

### Test an app

```bash
bash cmd-tools-testing.sh portainercesite                  # webship-js, the step pack, the users registry, a first feature
bash cmd-tools-testing.sh portainercesite --run            # run the suite in the container
bash cmd-tools-testing.sh portainercesite --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For a Portainer CE app it also adds `@webship-js/portainer-ce-steps`
to `package.json`, lists its step definitions in `cucumber.js` after webship-js's own, writes the users registry (the
handles above with the username the sign-in page asks for, overridable with `WEBSHIP_USER_<HANDLE>_USERNAME` and
`_PASSWORD`), the tags that keep the pack's assertions that must fail out of a normal run, and the app's address in
place of the starter's `http://localhost:8080`. It places `tests/features/site.feature` when the project has none.
Run it again and it adds what is missing and keeps what you changed.

A scenario of your own reads like this one, from the step pack's phrases (the skill `portainer-ce-scenarios` lists
them by area):

```gherkin
Feature: Containers
  Scenario: A container stopped and started again
    Given there is no container "webship-test-web"
    And I am logged in as "administrator"
    When I open "Containers" from the sidebar
    And I press "Add container" above the list
    And I fill in "Name" with "webship-test-web"
    And I choose "webship-idle:1.0" in the "Image" field
    And I turn off the "Always pull the image" switch
    And I submit the form with "Deploy the container"
    Then I should see the success notice "Container successfully created"
    When I select the row "webship-test-web"
    And I press "Stop" above the list
    Then the row "webship-test-web" should show "exited" in the "State" column
    And there is no container "webship-test-web"
```

`tests/features/site.feature` and the features of the step pack pass on an app built with `--install --add-users`.

## The AI items

`ai/` in the package holds one folder per kind, the manifest's `ai` block names each item, and `--install` places
it in the workspace folder of that kind.

| Kind | Item | Use it to |
| --- | --- | --- |
| Agent | `portainer-ce-site-builder` | Build, maintain or remove an app with the commands above, in containers only |
| Agent | `portainer-ce-tester` | Set the testing stack up, look at the admin in the Playwright MCP browser first, write scenarios from the pack's steps and run them; it never creates an account in a suite and never writes a platform name into a step phrase |
| Skill | `portainer-ce-scenarios` | Write a scenario from phrases that exist: the pack's steps by area, the handles of the users registry, the traps found on a real app, and four features that pass on an app with the test app and the default accounts |
| Command | `/portainer-ce-test <site> [feature or @tag]` | Run the suite of an app from inside a session: set up when missing, match every step, run, report what failed and why |
| Prompt | `portainer-ce-build-and-test` | Start a session that builds an app, says what it is, sets the testing stack up and runs the first feature |
| Prompt | `portainer-ce-scenarios-for-an-area` | Start a session that writes and runs the scenarios of one area of an app |

After `--install` each is in its folder on the dashboard. **Install** there puts an agent, a skill or a command
into Claude Code (`~/.claude/agents`, `~/.claude/skills`, `~/.claude/commands`), or from the command line:

```bash
cd ~/workspace/ai-agents   && bash cmd-tools-ai-items.sh portainer-ce-tester --install
cd ~/workspace/ai-skills   && bash cmd-tools-ai-items.sh portainer-ce-scenarios --install
cd ~/workspace/ai-commands && bash cmd-tools-ai-items.sh portainer-ce-test --install
```

A prompt is not installed: it is the whole `claude …` launch command of a new session, and the dashboard's
**New screen** form lists it as a template. By hand, fill the placeholders in and run the command of the file from
the folder it names.

The items are written for any AI CLI, with Claude Code as the default shape: the frontmatter and the file layout
are Claude Code's, the body of each item is plain Markdown that names no tool or feature of one CLI, a command says
in words what its arguments are, and the text between the triple quotes of a prompt can be given to another AI CLI
as it is.

Every step phrase the items show is checked against the definitions of the step pack and of webship-js
(`tests/fixtures/step-definitions.txt`), and every command and flag against the plugin's own.

## Develop it

```bash
npm install     # builds dist/ (TypeScript)
npm run lint
npm test        # the manifest, the commands, the AI items, the functions against a scaffolded project
```

CI runs the same on Node.js 24 and 26, parses every shell script, and runs the plugin's `features/portainer-ce.feature`
against a dashboard with this plugin installed (`webship/workspace/.github/workflows/plugin-browser-suite.yml`).

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.
