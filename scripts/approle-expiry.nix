# Standalone monitoring package. Installation requires a separate scoped identity.
let
  pin = (builtins.fromJSON (builtins.readFile ../devenv.lock)).nodes.nixpkgs.locked;
  pkgs = import (builtins.fetchTarball {
    url = "https://codeload.github.com/${pin.owner}/${pin.repo}/tar.gz/${pin.rev}";
    sha256 = pin.narHash;
  }) {};
in
pkgs.runCommand "approle-expiry" {} ''
  mkdir -p "$out"
  cat > "$out/approle-expiry.service" <<'UNIT'
  [Unit]
  Description=Observe AppRole expiry on Discovery
  ConditionHost=discovery
  After=openbao.service

  [Service]
  Type=oneshot
  LoadCredential=observer:/run/secrets/openbao-expiry-observer
  ExecStart=${pkgs.python3}/bin/python3 -IB ${./approle-expiry.py}
  UMask=0077
  CapabilityBoundingSet=
  NoNewPrivileges=yes
  PrivateTmp=yes
  ProtectSystem=strict
  ProtectHome=yes
  IPAddressDeny=any
  IPAddressAllow=localhost
  ReadWritePaths=/var/lib/node-exporter-textfile
  TimeoutStartSec=2min
  UNIT
  cat > "$out/approle-expiry.timer" <<'UNIT'
  [Unit]
  Description=Check AppRole expiries every six hours

  [Timer]
  OnCalendar=*-*-* 00,06,12,18:25:00 UTC
  Persistent=true

  [Install]
  WantedBy=timers.target
  UNIT
''
