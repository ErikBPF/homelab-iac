# Private credential expiry report

Run only on sanitized observations. This offline command does not contact an issuer, inspect state, rotate credentials, send notifications or gate deployments.

```sh
python3 -B scripts/credential-expiry.py <<'JSON'
{
  "approle": [{"lifetime_seconds": 2592000, "renewal_failed": true}],
  "harbor": [{"collected_at": 1735689600, "expires_at": 1735776000}]
}
JSON
```

Use a stable order from your private inventory. One row represents one credential generation. Leave an empty object in a missing slot. Each output array follows input order. An absent or empty array produces one missing observation for that issuer. The report cannot detect omitted individual rows. Keep the mapping local. Never pass raw API responses, accessors, token values, names or logs.

Use only existing, separately sanitized evidence. All fields are optional. Use positive integer UTC epoch seconds for timestamps.

| Field | Evidence |
| --- | --- |
| `expires_at` | Actual SecretID expiration from the issuer record, or the [Harbor robot expiry](https://raw.githubusercontent.com/goharbor/harbor/main/api/v2.0/swagger.yaml) for that generation. Convert to seconds upstream. Omit absent or unlimited dates. |
| `never_expires` | Harbor only. True for a verified unlimited deadline. Cannot accompany a finite deadline. Omit if uncertain. |
| `collected_at` | Last successful observation of this credential. Preserve the original timestamp when replaying a snapshot. |
| `renewal_failed` | Use true for an observed failure and false for an observed success of the associated renewal. Omit when no outcome exists. Successful session renewal says nothing about SecretID validity. |
| `lifetime_seconds` | Optional positive duration. Ignored for expiry. Neither [AppRole TTL](../components/openbao/modules/runtime-secret-foundation/main.tf) nor [robot duration](../components/harbor-iam/modules/fleet-readers/main.tf) establishes remaining time. |

The report marks collection stale after 24 hours and expiry due within seven days, inclusive. Expired means the recorded deadline has passed or is now. Later means beyond seven days. Always read collection status alongside expiry. Findings return zero. Malformed metadata returns 2 with a generic error.

Run `python3 -B tests/credential-expiry.py` for synthetic coverage. The standalone command remains offline. See the [Discovery report](2026-12-15-harbor-expiry.md) for the scheduled Harbor metadata projection and rollback.
