Feature: The app answers, its accounts log in, and a list works
  As the owner of the container-management app
  I want the sign-in, each default account and a list to work
  So that a build that came out broken is caught before anything else is tested

  # Placed by the workspace's testing setup as a starting point: it is yours to change.
  # The accounts are the default ones (cmd-tools-portainer-ce-cli.sh --add-users); a scenario logs in by a handle of
  # the users registry in cucumber.js, so no password is written here. It passes on an app built with --install
  # --add-users (the test content of the step pack).

  @critical
  Scenario: The app answers with its sign-in page
    Given I am an anonymous user
    When I go to "/"
    Then I should not be logged in

  Scenario: A standard user logs in and out again
    Given I log in as "user"
    Then I should be logged in as "user"
    When I log out
    Then I should not be logged in

  Scenario Outline: Each default account sees the environment
    Given I am logged in as "<user>"
    Then the environment "local" should be listed
    And the environment "local" should be "Up"

    Examples:
      | user          |
      | administrator |
      | user          |

  Scenario: A wrong password is refused
    When I try to log in as "user" with a wrong password
    Then the login should be refused with "Unable to login"
    And I should not be logged in

  Scenario: The containers list shows the test content
    Given I am logged in as "administrator"
    When I open "Containers" from the sidebar
    Then the "Containers" list should have a row with:
      | Name  | webship-web |
      | State | running     |

  Scenario: A volume made, then removed
    Given there is no volume "webship-test-site-data"
    And I am logged in as "administrator"
    When I open "Volumes" from the sidebar
    And I press "Add volume" above the list
    And I fill in "Name" with "webship-test-site-data"
    And I submit the form with "Create the volume"
    Then I should see the success notice "Volume successfully created"
    When I select the row "webship-test-site-data"
    And I press "Remove" above the list
    And I click "Remove" in the modal
    Then the volume "webship-test-site-data" should not exist
