Feature: Discovery publishes only bounded AppRole expiry evidence
  Scenario: Earliest deadline wins
    Given overlapping SecretIDs on a reader
    When Discovery polls the issuer
    Then the earliest deadline and count appear without credential material

  Scenario: Unavailable evidence cannot pass
    Given an empty role or a failed lookup
    When other roles are healthy
    Then the affected role has no positive deadline
    And empty and failed observations differ
