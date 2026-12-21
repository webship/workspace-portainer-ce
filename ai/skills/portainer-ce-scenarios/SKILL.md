---
name: portainer-ce-scenarios
description: Write webship-js scenarios for a Portainer CE container-management app in the Webship Workspace from phrases that exist — the step pack's steps by area (the sign-in page and who is signed in, the environments of the home page, the sidebar and the dashboard, the lists of containers, images, volumes, networks, stacks, users and teams with their search, rows, check boxes and buttons, the add forms with their choices, switches and compose file, a container's own page, the notices, the API steps that put the app back), the handles of the users registry, the traps found on a real app, and four features that pass on an app built with the test content and the default accounts. Use when writing or fixing a scenario for the app, choosing a step for a list or a form, or turning a manual check of a role into a feature.
---

# portainer-ce-scenarios

Scenarios for an app built with the Portainer CE plugin (`bash cmd-portainer-ce-project.sh <site> --install
--add-users`: the app, a Docker engine of the project's own with the test content, the default accounts) in a
container-based workspace (DDEV by default), tested with webship-js and `@webship-js/portainer-ce-steps` once
`bash cmd-tools-testing.sh <site>` set the project up. Every phrase below exists in the pack or in webship-js; a
scenario names no platform.

## The accounts

Log in by a handle of the users registry in `cucumber.js`: `administrator` (everything) and `user` (a standard user
in the team "Operators", which may use the environment "local"; no administration pages). Never write a password;
never create or delete an account in a suite.

## The session, the environments and the frame

```gherkin
Given I log in as "user"
Given I am logged in as "administrator"
When I try to log in as "user" with a wrong password
When I try to log in with the username "nobody" and the password "Not-the-password-1"
Then the login should be refused with "Unable to login"
Then I should be logged in as "user"
Then I should not be logged in
When I log out
Then the environment "local" should be listed
Then the environment "local" should be "Up"
When I open the environment "local"
When I open "Containers" from the sidebar
Then the sidebar should not offer "Users"
Then the dashboard should count 2 containers
Then I should see the success notice "Container successfully created"
Then the "Status" detail should show "Running"
```

## Lists

```gherkin
When I search the "Containers" list for "worker"
Then the "Containers" list should have a row "webship-web"
Then the list should not have a row "webship-test-web"
Then the list should have a row with:
  | Name  | webship-worker |
  | State | exited         |
Then the row "webship-web" should show "running" in the "State" column
Then the list should show 1 row
When I select the row "webship-test-web"
When I press "Stop" above the list
When I press "Add container" above the list
When I open the row "webship-web"
When I click "Remove" in the modal
```

## Forms

```gherkin
When I fill in "Name" with "webship-test-web"
When I choose "webship-idle:1.0" in the "Image" field
When I turn off the "Always pull the image" switch
When I pick the "Upload" choice
When I upload the compose file "compose.yml"
When I submit the form with "Deploy the container"
```

## Putting the app back, and checking it through its API

```gherkin
Given there is no container "webship-test-web"
Given there is no stack "webship-test-stack"
Then the network "webship-test-net" should exist
Then the volume "webship-test-data" should not exist
```

## Traps found on a real app

- A list's buttons act on the rows checked: select the row again after an action, the list forgets it.
- Removing a container, a stack, a network, a volume or a team asks first: `When I click "Remove" in the modal`.
- The add forms of teams and stacks label their name "Name*": `When I fill in "Name*" with "…"`.
- Send a form with `When I submit the form with "…"`: some buttons keep a hidden spinner text that the built-in
  `I press` reads too.
- The image `webship-idle:1.0` of the build keeps its containers running; `alpine` alone exits at once. Turn off
  "Always pull the image": the engine has no registry account and the image is local.
- A volume in no container's use shows "Unused" beside its name; the steps read the name before it.

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Portainer CE.** Start with `ch07-waiting-dynamic-content.md` (waiting on the app's own signals, never on the clock),
  `ch10-authentication-authorization.md` (logins, refusals and what each role may do) and
  `ch06-form-testing-recipes.md` (the fields, messages and buttons of a form).

## Examples

Four features that pass on an app built with `--install --add-users`, in `examples/`:
`examples/session.feature`, `examples/environments.feature`, `examples/containers.feature`,
`examples/resources.feature`.
