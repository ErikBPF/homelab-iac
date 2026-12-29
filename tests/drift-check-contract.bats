#!/usr/bin/env bats

setup() {
  # A simulated drift run must never notify operators or replace their status file.
  unset DISCORD_WEBHOOK_URL DRIFT_RESULT_FILE
}

@test "drift pin refresh retains the previously monitored unit set" {
  python3 - <<'PY'
import json
import os
from pathlib import Path
import subprocess
import tempfile

files = subprocess.check_output(["git", "ls-files", "*/terragrunt.hcl"], text=True)
units = {path.rsplit("/", 1)[0] for path in files.splitlines()}
with tempfile.TemporaryDirectory() as temporary:
    directory = Path(temporary)
    command = directory / "terragrunt"
    command.write_text("#!/usr/bin/env python3\nimport json, os, sys\n"
                       "open(os.environ['DRIFT_ARGS'], 'w').write(json.dumps(sys.argv[1:]))\n")
    command.chmod(0o700)
    output = directory / "args.json"
    env = dict(os.environ, PATH=f"{directory}:{os.environ['PATH']}", DRIFT_ARGS=str(output))
    subprocess.run(["bash", "bin/drift-check.sh"], env=env, check=True, stdout=subprocess.DEVNULL)
    args = json.loads(output.read_text())
assert args[:2] == ["run", "--all"], args
filters = [args[i+1] for i, arg in enumerate(args) if arg == "--filter"]
expected = Path("tests/fixtures/drift-monitored-units.txt").read_text().splitlines()
assert "components/litellm/environments/home/romozina-key" in filters
assert "components/openbao/environments/home/romozina-litellm" in filters
assert filters == expected and set(filters) <= units, filters
assert all(unit.count("/") and not unit.startswith("!") for unit in filters)
PY
}

@test "drift check exposes the state key to dependency tofu commands" {
  run grep -F 'export TF_VAR_state_passphrase="${TF_VAR_state_passphrase:-${UNIFI_STATE_PASSPHRASE:-}}"' bin/drift-check.sh

  [ "$status" -eq 0 ]
}

@test "drift check executes its pinned working tree without git refresh" {
  run grep -E 'git (pull|fetch|clone)' bin/drift-check.sh

  [ "$status" -eq 1 ]
}

@test "drift check serializes fresh-source initialization" {
  run grep -F -- "--parallelism 1" bin/drift-check.sh

  [ "$status" -eq 0 ]
}

@test "drift check initializes the excluded dependency units before planning" {
  log="$BATS_TEST_TMPDIR/calls"
  cat > "$BATS_TEST_TMPDIR/terragrunt" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$log"
exit 0
SH
  chmod 700 "$BATS_TEST_TMPDIR/terragrunt"
  : > "$log"

  run env PATH="$BATS_TEST_TMPDIR:$PATH" bash bin/drift-check.sh

  [ "$status" -eq 0 ]
  first=$(sed -n 1p "$log")
  main=$(grep -F 'run --all' "$log" | tail -1)
  [[ "$first" == *"--filter components/openbao/environments/home/ha-tts"* ]]
  [[ "$first" == *"init"* ]]
  [[ "$first" != *"plan"* ]]
  [[ "$main" == *"plan"* ]]
  [[ "$main" != *"components/openbao/environments/home/ha-tts"* ]]
}

@test "drift check excludes the disposable LiteLLM lifecycle canary" {
  run grep -Fx components/litellm/environments/home/canary tests/fixtures/drift-monitored-units.txt
  [ "$status" -eq 1 ]
}

@test "drift alert keeps the changed attribute lines and names the units" {
  cat > "$BATS_TEST_TMPDIR/terragrunt" <<'SH'
#!/usr/bin/env bash
printf '%s\n' \
  '19:57:07.953 STDOUT [tailscale/dns] tofu: No changes. Your infrastructure matches the configuration.' \
  '19:57:07.953 STDOUT [github/repos] tofu:   # github_repository.this["aster"] will be updated in-place' \
  '19:57:07.953 STDOUT [github/repos] tofu:       ~ visibility = "public" -> "private"' \
  '19:57:07.953 STDOUT [github/repos] tofu:         # (34 unchanged attributes hidden)' \
  '19:57:07.953 STDOUT [github/repos] tofu: Plan: 0 to add, 2 to change, 0 to destroy.'
exit 2
SH
  chmod 700 "$BATS_TEST_TMPDIR/terragrunt"

  run env PATH="$BATS_TEST_TMPDIR:$PATH" bash bin/drift-check.sh

  [ "$status" -eq 2 ]
  [[ "$output" == *"DRIFT DETECTED in: github/repos"* ]]
  [[ "$output" == *'~ visibility = "public" -> "private"'* ]]
  [[ "$output" != *"unchanged attributes hidden"* ]]
  [[ "$output" != *"tailscale/dns"* ]]
  [[ "$output" != *"No changes"* ]]
}

@test "drift alert survives clean units ahead of a late drifting unit" {
  cat > "$BATS_TEST_TMPDIR/terragrunt" <<'SH'
#!/usr/bin/env bash
for unit in adguard/config adguard/filtering cloudflare/access cloudflare/dns cloudflare/tunnel; do
  printf '%s\n' "19:57:07.953 STDOUT [$unit] tofu: No changes. Your infrastructure matches the configuration."
done
for attr in one two three four five six seven eight; do
  printf '%s\n' "19:57:07.953 STDOUT [unifi/environments/home/wlan] tofu:       ~ $attr = \"a\" -> \"b\""
done
printf '%s\n' '19:57:07.953 STDOUT [unifi/environments/home/wlan] tofu: Plan: 0 to add, 8 to change, 0 to destroy.'
exit 2
SH
  chmod 700 "$BATS_TEST_TMPDIR/terragrunt"

  run env PATH="$BATS_TEST_TMPDIR:$PATH" bash bin/drift-check.sh

  [ "$status" -eq 2 ]
  [[ "$output" == *"DRIFT DETECTED in: unifi/environments/home/wlan"* ]]
  [[ "$output" == *'eight = "a" -> "b"'* ]]
  [[ "$output" == *"Plan: 0 to add, 8 to change, 0 to destroy."* ]]
}

@test "drift alert payload stays inside Discord's content limit for the full scope" {
  cat > "$BATS_TEST_TMPDIR/terragrunt" <<'SH'
#!/usr/bin/env bash
fixture="tests/fixtures/drift-monitored-units.txt"
while read -r unit; do
  printf '%s\n' "19:57:07.953 STDOUT [$unit] tofu:   # resource.this[\"x\"] will be updated in-place"
  for i in 1 2 3 4 5 6 7 8 9 10; do
    printf '%s\n' "19:57:07.953 STDOUT [$unit] tofu:       ~ attribute_$i = \"aaaaaaaaaa\" -> \"bbbbbbbbbb\""
  done
  printf '%s\n' "19:57:07.953 STDOUT [$unit] tofu: Plan: 0 to add, 10 to change, 0 to destroy."
done < "$fixture"
exit 2
SH
  cat > "$BATS_TEST_TMPDIR/curl" <<'SH'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do
  if [ "$1" = "--data" ]; then shift; printf '%s' "$1" > "$DISCORD_PAYLOAD"; fi
  shift
done
SH
  chmod 700 "$BATS_TEST_TMPDIR/terragrunt" "$BATS_TEST_TMPDIR/curl"

  disc_payload="$BATS_TEST_TMPDIR/payload.json"
  run env PATH="$BATS_TEST_TMPDIR:$PATH" DISCORD_PAYLOAD="$disc_payload" \
    DISCORD_WEBHOOK_URL="https://example.invalid/webhook" bash bin/drift-check.sh

  [ "$status" -eq 2 ]
  content_bytes=$(jq -r .content "$disc_payload" | wc -c)
  [ "$content_bytes" -lt 2000 ]
  jq -r .content "$disc_payload" | grep -q 'homelab-iac drift'
  jq -r .content "$disc_payload" | grep -q '\[adguard/config\]'
}

@test "structured result distinguishes drift execution and notification outcomes without plan data" {
  python3 - <<'PY'
import hashlib, json, os, pathlib, subprocess, tempfile
with tempfile.TemporaryDirectory() as temporary:
    root = pathlib.Path(temporary)
    tg = root / 'terragrunt'
    tg.write_text('#!/bin/sh\n[ "$TF_VAR_state_passphrase" = "fixture-passphrase" ] || exit 9\nprintf "%s\\n" "private-plan-fixture"\nexit "$FIXTURE_EXIT"\n')
    tg.chmod(0o700)
    curl = root / 'curl'
    curl.write_text('#!/bin/sh\nexit "$FIXTURE_DELIVERY"\n')
    curl.chmod(0o700)
    for code, delivery, outcome, notice in [(0,0,'clean','not-required'), (2,0,'drift','delivered'), (2,1,'drift','failed'), (2,0,'drift','not-configured'), (1,0,'error','delivered'), (1,1,'error','failed')]:
        result = root / 'result.json'
        result.unlink(missing_ok=True)
        env = dict(PATH=f'{root}:{os.environ["PATH"]}', HOME=str(root), FIXTURE_EXIT=str(code), FIXTURE_DELIVERY=str(delivery), UNIFI_STATE_PASSPHRASE='fixture-passphrase', DISCORD_WEBHOOK_URL='https://example.invalid/fixture', DRIFT_RESULT_FILE=str(result), DRIFT_SOURCE_REVISION='a'*40)
        if notice == 'not-configured':
            env.pop('DISCORD_WEBHOOK_URL')
        run = subprocess.run(['bash','bin/drift-check.sh'],env=env,capture_output=True,text=True)
        assert run.returncode == code, (code,run.returncode)
        assert result.exists(), 'structured result not published'
        value = json.loads(result.read_text())
        assert value == dict(schemaVersion=1, outcome=outcome, notification=notice, sourceRevision='a'*40, scopeSha256=hashlib.sha256(pathlib.Path('tests/fixtures/drift-monitored-units.txt').read_bytes()).hexdigest()), value
        assert result.stat().st_mode & 0o777 == 0o600
        assert 'private-plan-fixture' not in result.read_text()
        assert 'fixture-passphrase' not in result.read_text()
PY
}

@test "interrupted plans cannot reuse a previous clean result and expose unknown sentinels" {
  python3 - <<'PY'
import json, os, pathlib, signal, subprocess, tempfile, time
with tempfile.TemporaryDirectory() as temporary:
    root = pathlib.Path(temporary)
    tg = root / 'terragrunt'
    tg.write_text('#!/bin/sh\nif [ "$FIXTURE_WAIT" = 1 ]; then touch "$FIXTURE_READY"; exec sleep 30; fi\nexit 0\n')
    tg.chmod(0o700)
    result, ready = root / 'result.json', root / 'ready'
    env = dict(PATH=f'{root}:{os.environ["PATH"]}', HOME=str(root), FIXTURE_WAIT='0', FIXTURE_READY=str(ready), DRIFT_RESULT_FILE=str(result), DRIFT_SOURCE_REVISION='a'*40, DISCORD_WEBHOOK_URL='https://example.invalid/fixture')
    for interrupt in (signal.SIGKILL, signal.SIGTERM):
        env['FIXTURE_WAIT'] = '0'
        subprocess.run(['bash','bin/drift-check.sh'], env=env, check=True, capture_output=True)
        assert json.loads(result.read_text())['outcome'] == 'clean'
        env.update(FIXTURE_WAIT='1', DRIFT_SOURCE_REVISION='invalid')
        ready.unlink(missing_ok=True)
        process = subprocess.Popen(['bash','bin/drift-check.sh'], env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, start_new_session=True)
        try:
            deadline = time.monotonic() + 5
            while not ready.exists() and time.monotonic() < deadline:
                time.sleep(.01)
            assert ready.exists(), 'stub plan did not start'
            os.killpg(process.pid, interrupt)
            process.communicate(timeout=5)
            assert process.returncode != 0
            if interrupt == signal.SIGKILL:
                assert not result.exists(), 'killed plan retained previous clean result'
            else:
                value = json.loads(result.read_text())
                assert value['outcome'] == 'error', value
                assert value['notification'] == 'unknown', value
                assert value['sourceRevision'] == 'unknown', value
        finally:
            if process.poll() is None:
                os.killpg(process.pid, signal.SIGKILL)
                process.communicate(timeout=5)
PY
}

@test "invalid monitored unit lists fail before either runner starts Terragrunt" {
  local root="$BATS_TEST_TMPDIR/repo"
  mkdir -p "$root/tests/fixtures" "$root/github/repos"
  cp -R bin "$root/"
  touch "$root/github/repos/terragrunt.hcl"
  printf '%s\n' '#!/bin/sh' 'touch "$CALLED"' > "$BATS_TEST_TMPDIR/terragrunt"
  chmod +x "$BATS_TEST_TMPDIR/terragrunt"
  export PATH="$BATS_TEST_TMPDIR:$PATH" CALLED="$root/called"
  for invalid in '' 'untracked/missing' 'github/*' '!github/repos' $'github/repos\ngithub/repos'; do
    printf '%s\n' "$invalid" > "$root/tests/fixtures/drift-monitored-units.txt"
    for script in drift-check iac-apply; do
      run bash "$root/bin/$script.sh"
      [ "$status" -eq 1 ]
      [ ! -e "$CALLED" ]
    done
  done
}
