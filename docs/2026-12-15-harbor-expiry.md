# Discovery Harbor expiry observation

**15 December 2026 UTC · homelab-iac · monitoring only**

> close remaing gaps

The [read-only projection](../scripts/harbor-expiry.sql) collects enabled robot deadlines directly from Harbor's local registry database, sorted by ID. No names, IDs, accessors or credential values enter the [offline reporter](2026-12-14-credential-expiry.md). Row order can change when robots are added, removed or disabled. This service runs on Discovery using the existing local Docker and PostgreSQL operator boundary. The SQL is fixed inside an immutable package. No credentials, grants, API logins or remote database listeners are added.

Only matching `duration = -1` and `expiresat = -1` yield `never`. [Harbor 2.15.2's controller](https://github.com/goharbor/harbor/blob/v2.15.2/src/controller/robot/controller.go#L100-L109) writes that pair for unlimited robots. Missing or ambiguous sentinels remain unknown. AppRole stays missing until sanitized SecretID deadlines are available. Local agent health, configured TTL and file timestamps cannot establish them.

## Verification

The empty projection failed the expected-expiry assertion. The completed version passed both tests below, including a disposable PostgreSQL fixture on a private socket. Use PostgreSQL tools on PATH as an unprivileged user.

```sh
python3 -B tests/credential-expiry.py
bash tests/harbor-expiry.sh
out=$(nix-build scripts/harbor-expiry.nix --no-out-link)
systemd-analyze verify "$out"/harbor-expiry-observation.{service,timer}
```

The initial Discovery run at 03:09 UTC found 13 enabled robots beyond seven days and three without expiration. The timer runs at 00:15, 06:15, 12:15 and 18:15 UTC. Check `systemctl show harbor-expiry-observation.service -p Result` and `systemctl list-timers harbor-expiry-observation.timer`. The private root-owned report at `/var/lib/harbor-expiry-observation/latest.json` changes atomically on success. Check its modification time before reading cached statuses. A failed collection leaves the previous file intact. Treat an absent report or one older than 24 hours as missing or stale. No external alert is sent.

## Installation and rollback

Build with the command above on Discovery from a reviewed copy of `devenv.lock`, the Nix expression, SQL and reporter. Do not source the development shell. Compare the resulting path with the reviewed build. Run these commands only for an initial installation with unused paths and a root-owned systemd search directory. The links live outside NixOS-managed directories.

```sh
set -eu
name=harbor-expiry-observation
base=/usr/local/lib/systemd/system
sudo nix-store -r --add-root "/nix/var/nix/gcroots/$name" "$out"
sudo install -d -m 0755 "$base/timers.target.wants"
sudo ln -s "$out/$name.service" "$base/$name.service"
sudo ln -s "$out/$name.timer" "$base/$name.timer"
sudo ln -s "../$name.timer" "$base/timers.target.wants/$name.timer"
sudo systemctl daemon-reload
sudo systemctl start "$name.service" "$name.timer"
systemctl list-dependencies --plain timers.target | grep -F "$name.timer"
```

The explicit target dependency starts the static timer on boot. Boot persistence was configured and the target relationship verified without rebooting. To roll back, check these links still belong to this installation. Stop the units and remove only those links. Keep the private report for review.

```sh
name=harbor-expiry-observation
base=/usr/local/lib/systemd/system
sudo systemctl stop "$name.timer" "$name.service"
sudo unlink "$base/timers.target.wants/$name.timer"
sudo unlink "$base/$name.timer"
sudo unlink "$base/$name.service"
sudo systemctl daemon-reload
sudo unlink "/nix/var/nix/gcroots/$name"
```
