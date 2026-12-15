# Build only the two observation units and their dependencies. No devenv hooks.
let
  pin = (builtins.fromJSON (builtins.readFile ../devenv.lock)).nodes.nixpkgs.locked;
  pkgs = import (builtins.fetchTarball {
    url = "https://codeload.github.com/${pin.owner}/${pin.repo}/tar.gz/${pin.rev}";
    sha256 = pin.narHash;
  }) {};
  observe = pkgs.writeShellScript "harbor-expiry-observation" ''
    set -euo pipefail
    cd "$STATE_DIRECTORY"
    /run/current-system/sw/bin/docker exec -i harbor-db psql -X -qAt -v ON_ERROR_STOP=1 \
      -U postgres -d registry < ${./harbor-expiry.sql} |
      ${pkgs.python3}/bin/python3 -IB ${./credential-expiry.py} > latest.tmp
    ${pkgs.coreutils}/bin/mv -f latest.tmp latest.json
  '';
in
pkgs.runCommand "harbor-expiry-observation" {} ''
  mkdir -p "$out"
  cat > "$out/harbor-expiry-observation.service" <<'EOF'
  [Unit]
  Description=Record Harbor robot expiry status
  After=docker.service

  [Service]
  Type=oneshot
  StateDirectory=harbor-expiry-observation
  StateDirectoryMode=0700
  UMask=0077
  ExecStart=${observe}
  TimeoutStartSec=30
  PrivateTmp=true
  NoNewPrivileges=true
  ProtectSystem=strict
  ProtectHome=true
  EOF
  cat > "$out/harbor-expiry-observation.timer" <<'EOF'
  [Unit]
  Description=Observe Harbor robot expiry every six hours

  [Timer]
  OnCalendar=*-*-* 00,06,12,18:15:00 UTC
  Persistent=true
  EOF
''
