# Logins of the vault: added with a password from the web vault's own generator, found by the search, sent to the
# trash, restored, and deleted for good. What a scenario adds, it deletes.
Feature: Logins in the vault
  A login added to the vault is listed and found by the search; deleted, it goes to the trash, from where it is
  restored or deleted for good.

  Background:
    Given the password manager has the account "tester"
    And I am signed in to the password manager as "tester"

  Scenario: A login added, found, and deleted for good
    When I add the login "Webship mail" for "webship-user" with a generated password
    Then the vault should list "Webship mail" for "webship-user"
    When I search the vault for "Webship mail"
    Then the vault search should find "Webship mail"
    When I search the vault for "nothing-like-this"
    Then the vault search should find nothing
    When I delete the item "Webship mail"
    Then the vault should not list "Webship mail"
    And the trash should list "Webship mail"
    When I delete the item "Webship mail" for good
    Then the trash should not list "Webship mail"

  Scenario: A login restored from the trash
    When I add the login "Webship bank" for "webship-user"
    And I delete the item "Webship bank"
    Then the trash should list "Webship bank"
    When I restore the item "Webship bank"
    Then the vault should list "Webship bank"
    When I delete the item "Webship bank"
    And I delete the item "Webship bank" for good
    Then the trash should not list "Webship bank"
