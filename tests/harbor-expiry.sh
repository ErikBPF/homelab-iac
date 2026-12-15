#!/usr/bin/env bash
# Run only against a disposable PostgreSQL cluster with a private socket.
set -euo pipefail
cd "$(dirname "$0")/.."
unset PGHOSTADDR PGSERVICE PGSERVICEFILE PGPORT PGOPTIONS
root=$(mktemp -d)
trap 'pg_ctl -D "$root/db" -m immediate stop >/dev/null 2>&1 || true; rm -rf -- "$root"' EXIT
initdb -D "$root/db" -U fixture --auth-local=trust --auth-host=reject --no-sync >/dev/null
pg_ctl -D "$root/db" -o "-k $root -c listen_addresses=''" -l "$root/log" start >/dev/null
db=(psql -X -qAt -v ON_ERROR_STOP=1 -h "$root" -U fixture -d postgres)
"${db[@]}" <<'SQL'
CREATE TABLE public.robot (id integer, disabled boolean, expiresat bigint, duration integer, name text, secret text);
INSERT INTO public.robot VALUES
    (4, false, -1, 365, 'private', 'private'),
    (3, false, -1, -1, 'private', 'private'),
    (2, false, 1, 365, 'private', 'private'),
    (1, true, 2, 365, 'private', 'private');
SQL
"${db[@]}" < scripts/harbor-expiry.sql | python3 -B scripts/credential-expiry.py | python3 -c '
import json, sys
data = json.load(sys.stdin)
assert [(r["expiry"], r["collection"]) for r in data["harbor"]] == [
    ("expired", "fresh"), ("never", "fresh"), ("unknown", "fresh")
]
assert data["approle"][0]["collection"] == "missing"
'
"${db[@]}" -c 'DELETE FROM public.robot'
"${db[@]}" < scripts/harbor-expiry.sql | python3 -c '
import json, sys
assert json.load(sys.stdin) == {"harbor": []}
'
