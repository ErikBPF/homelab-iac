Feature: Verify the supervised provider cutover
  Scenario: Stale consumers block acceptance
    Given a saved provider replacement
    When the mirror or reloaded operator environment differs
    Then verification stops without sending a credential to the provider

  Scenario: Consumer identity must match
    Given the stored, mirrored and reloaded credentials agree
    When the provider confirms the configured identity
    Then verification succeeds without printing the credential
