Feature: A supervised OpenBao writer policy change
  Scenario: Review and apply one encrypted plan
    Given an operator token on stdin and a change to an exact secret path
    When the operator plans and approves the displayed digest
    Then only the reviewed writer policy is applied and checked for drift

  Scenario: Refuse unsafe or unrelated changes
    Given an absent token, altered plan, wildcard grant or unrelated change
    When the operator requests a plan or apply
    Then no mutation occurs and no credential is printed

  Scenario: Only three LiteLLM handoffs allow metadata updates
    Given the writer policy for the existing HA, Cognee and Romozina handoffs
    When the Vault provider writes custom metadata during a rotation
    Then only those three exact metadata paths allow read and update
    And all other metadata paths remain read-only
