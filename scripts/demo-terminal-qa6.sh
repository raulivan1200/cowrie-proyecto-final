#!/usr/bin/env bash
set -euo pipefail

# Consultas de solo lectura sobre la corrida QA6 ya guardada.
evidence=/home/kali/cowrie-lab-qa6-20261208/evidence
hold_seconds=${DEMO_HOLD_SECONDS:-10}
lead_in_seconds=${DEMO_LEAD_IN_SECONDS:-3}
tail_seconds=${DEMO_TAIL_SECONDS:-4}

run() {
  printf '\n'
  set -x
  "$@"
  { set +x; } 2>/dev/null
  sleep "$hold_seconds"
}

sleep "$lead_in_seconds"
run ip netns list
run cat "$evidence/topology.txt"
run cat "$evidence/integration-run.txt"
run cat "$evidence/nftables-ruleset-after-tests.txt"
run cat "$evidence/wan-to-lan-block.txt"
run cat "$evidence/dmz-to-lan-block.txt"
run cat "$evidence/ssh-admin-result.txt"
run cat "$evidence/dmz-service-listen.txt"
run cat "$evidence/lan-service-listen.txt"

sleep "$tail_seconds"
