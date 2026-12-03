#!/usr/bin/env bash
set -uo pipefail
deadline=$(( $(date +%s) + ${1:-240} ))

check_ssh() { ssh-keyscan -T 5 127.0.0.1 2>/dev/null | grep -q 'ssh-'; }
check_rustdesk() { ss -Hltn '( sport = :21118 )' | grep -q .; }
check_session() {
  local s
  s=$(loginctl list-sessions --no-legend | awk '$4 == "seat0" {print $1; exit}')
  [ -n "$s" ] && [ "$(loginctl show-session "$s" -p State --value)" = active ]
}

failed=""
for c in check_ssh check_rustdesk check_session; do
  until "$c"; do
    if [ "$(date +%s)" -ge "$deadline" ]; then failed="$failed $c"; break; fi
    sleep 5
  done
done

echo "info: wg handshakes: $(wg show wg0 latest-handshakes 2>&1 | tr '\n' ' ')"
echo "info: relay connections: $(ss -Htn state established '( dport = :21116 or dport = :21117 )' | wc -l)"

if [ -n "$failed" ]; then echo "health FAILED:$failed"; exit 1; fi
echo "health OK"
