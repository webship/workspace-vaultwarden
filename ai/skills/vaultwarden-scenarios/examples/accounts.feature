# Accounts of the password manager: signed up through the web vault's forms, signed in and out, a wrong master
# password refused, and the vault locked and unlocked. Master passwords come from the environment.
Feature: Accounts of the password manager
  An account signs in with its email and master password, locks its vault and unlocks it, and signs out; a wrong
  master password is refused at the sign-in and at the lock screen.

  Background:
    Given the password manager has the account "tester"

  Scenario: Signed in, locked, unlocked and signed out
    Given I am signed in to the password manager as "tester"
    When I lock the vault
    Then the vault should be locked
    When I unlock the vault as "tester"
    Then the vault should be unlocked
    When I sign out of the password manager
    Then I should not be signed in to the password manager

  Scenario: A wrong master password at the sign-in
    When I try to sign in to the password manager as "tester" with a wrong master password
    Then the password manager should say "Invalid master password"
    And I should not be signed in to the password manager

  Scenario: A wrong master password at the lock screen
    Given I am signed in to the password manager as "tester"
    When I lock the vault
    And I try to unlock the vault with a wrong master password
    Then the password manager should say "Invalid master password"
    And the vault should be locked
