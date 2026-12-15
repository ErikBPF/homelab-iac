"""Report only closed-set statuses from pre-sanitized issuer metadata."""
import json
import sys
import time

DAY = 86400
MAX_TIMESTAMP = 253402300799  # Last UTC second of year 9999.
KINDS = ("approle", "harbor")


def observe(row, now, kind=None):
    if not isinstance(row, dict) or row.keys() - {
        "collected_at", "expires_at", "lifetime_seconds", "renewal_failed", "never_expires"
    }:
        raise ValueError
    for key in ("collected_at", "expires_at", "lifetime_seconds"):
        value = row.get(key)
        if value is not None and (type(value) is not int or value <= 0):
            raise ValueError
        if key != "lifetime_seconds" and value is not None and value > MAX_TIMESTAMP:
            raise ValueError
    collected = row.get("collected_at")
    if collected and collected > now:
        raise ValueError
    failed = row.get("renewal_failed")
    if failed is not None and type(failed) is not bool:
        raise ValueError

    collection = "missing"
    if collected:
        collection = "stale" if now - collected >= DAY else "fresh"

    never = row.get("never_expires", False)
    if "never_expires" in row and (kind != "harbor" or type(never) is not bool):
        raise ValueError
    expiry = "never" if never else "unknown"
    expires = row.get("expires_at")
    if expires and never:
        raise ValueError
    if expires:
        expiry = "due" if expires <= now + 7 * DAY else "later"
        if expires <= now:
            expiry = "expired"

    renewal = "unknown" if failed is None else ("failed" if failed else "ok")
    return {"collection": collection, "expiry": expiry, "renewal": renewal}


def report(data):
    if not isinstance(data, dict) or data.keys() - set(KINDS):
        raise ValueError
    now = int(time.time())
    result = {}
    for kind in KINDS:
        rows = data.get(kind, [])
        if not isinstance(rows, list):
            raise TypeError
        result[kind] = [observe(row, now, kind) for row in rows or [{}]]
    return result


if __name__ == "__main__":
    try:
        print(json.dumps(report(json.load(sys.stdin))))
    except (ValueError, TypeError, RecursionError):
        print("Invalid credential metadata", file=sys.stderr)
        sys.exit(2)
