Feature: The Portainer CE plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Portainer CE builder, each
  AI folder lists the items of its kind the plugin ships, and the Plugins page lists the plugin
  with its steps.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Portainer CE"
     When I go to "/settings/plugin/portainer-ce"
     Then I should see "@webship.co/workspace-portainer-ce"
      And I should see "cmd-portainer-ce-project.sh"
      And I should see "portainer-ce-site-builder"

  Scenario: A sites folder offers the Portainer CE builder
    Given I am on "/dev"
     Then "option[value='cmd-portainer-ce-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=portainer-ce-"
     Then I should see "portainer-ce-site-builder"
      And I should see "portainer-ce-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=portainer-ce-scenarios"
     Then I should see "portainer-ce-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=portainer-ce-test"
     Then I should see "portainer-ce-test"

  Scenario: The AI Prompts folder lists the prompts the plugin ships
    Given I am on "/ai-prompts?q=portainer-ce-"
     Then I should see "portainer-ce-build-and-test"
      And I should see "portainer-ce-scenarios-for-an-area"
