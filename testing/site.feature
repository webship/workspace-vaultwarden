# A first feature for a Vaultwarden project of the workspace, written by its plugin's testing setup: an account signed
# up (at the first run) and in, a login added and deleted for good, the vault locked and unlocked, and the admin panel
# refusing a wrong token. The step pack (@webship-js/vaultwarden-steps) has more: folders, search, the trash, the
# admin panel's accounts.
Feature: The project's password manager
  An account keeps a login in its vault, locks it and unlocks it; the admin panel refuses a wrong token.

  Background:
    Given the password manager has the account "tester"

  Scenario: A login added and deleted for good, the vault locked and unlocked
    Given I am signed in to the password manager as "tester"
    When I add the login "Webship first feature" for "webship-user" with a generated password
    Then the vault should list "Webship first feature" for "webship-user"
    When I delete the item "Webship first feature"
    And I delete the item "Webship first feature" for good
    Then the vault should not list "Webship first feature"
    When I lock the vault
    Then the vault should be locked
    When I unlock the vault as "tester"
    Then the vault should be unlocked

  Scenario: The admin panel refuses a wrong token
    When I try the admin panel with a wrong token
    Then the admin panel should refuse the token
    And the password manager's server should be alive
