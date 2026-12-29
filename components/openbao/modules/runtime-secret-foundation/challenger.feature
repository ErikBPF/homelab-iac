Feature: Isolate Challenger login credentials
  # Regression coverage in tests/harbor-oidc-contract.bats. No Gherkin runner.
  Scenario: Isolate Challenger login credentials
    Given the existing Endeavour read policies
    When the Challenger role is declared
    Then it has a distinct role name and the same two read policies and lifetimes
