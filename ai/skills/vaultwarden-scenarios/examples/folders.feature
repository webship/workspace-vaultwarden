# Folders of the vault: added, a login put in one, and deleted, the login with it.
Feature: Folders in the vault
  A folder is added from the vault's menu, holds a login, and is deleted.

  Background:
    Given the password manager has the account "tester"
    And I am signed in to the password manager as "tester"

  Scenario: A folder with a login in it
    When I add the folder "Webship folder"
    Then the password manager should say "Folder saved"
    And the vault should have the folder "Webship folder"
    When I add the login "Webship shop" for "buyer" in the folder "Webship folder"
    Then the vault should list "Webship shop" for "buyer"
    When I delete the item "Webship shop"
    And I delete the item "Webship shop" for good
    And I delete the folder "Webship folder" from the vault
    Then the vault should not have the folder "Webship folder"
