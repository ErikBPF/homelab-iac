Feature: Verify the supervised provider cutover
  Scenario: Stale consumers block acceptance
    Given a saved provider replacement
    When the mirror or reloaded operator environment differs
    Then verification stops without sending a credential to the provider

  Scenario: Consumer identity must match
    Given the stored, mirrored and reloaded credentials agree
    When the provider confirms the configured identity
    Then verification succeeds without printing the credential

  Scenario: Check the stored provider deadline
    Given a trusted operator with the encrypted provider configuration
    When the operator checks the provider key's expiry
    Then only an authenticated identity without an explicit block with over seven days remaining passes
    And missing or ambiguous evidence never reports a healthy credential

  Scenario: Expiry checks cannot mutate credentials
    Given an expiry check and a conflicting operation
    When the command parses the options
    Then it refuses the combination before reading credentials
