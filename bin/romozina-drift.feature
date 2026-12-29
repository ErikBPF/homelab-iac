Feature: Read-only Romozina drift detection
  Scenario: Scheduled plans include both Romozina units
    When the scheduled drift check selects its units
    Then it plans the dedicated key and OpenBao publication
  Scenario: The main poller excludes both Romozina units
    When the automatic apply runner plans a revision
    Then it never selects either Romozina unit even with an empty denylist
    And the existing managed units remain selected
