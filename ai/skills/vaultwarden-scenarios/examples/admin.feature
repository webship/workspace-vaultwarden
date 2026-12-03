# The admin panel: its token from the environment, a wrong one refused, the accounts listed, one deleted (and made
# again by the next run's Background). And the server's own health answer and configuration.
Feature: The admin panel and the server
  The admin panel lets its token in and refuses any other; it lists the accounts and deletes one. The server answers
  its health check and its configuration in JSON.

  Scenario: The admin panel refuses a wrong token
    When I try the admin panel with a wrong token
    Then the admin panel should refuse the token

  Scenario: An account listed and deleted in the admin panel
    Given the password manager has the account "other"
    And I am signed in to the admin panel
    Then the admin panel should list the account "other"
    When I delete the account "other" in the admin panel
    Then the admin panel should not list the account "other"

  Scenario: The server's health and configuration
    Then the password manager's server should be alive
    Given the API base URL is "/"
    When I send a GET request to "/api/config"
    Then the API response code should be 200
