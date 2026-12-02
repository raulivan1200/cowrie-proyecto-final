#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then echo 'Ejecuta como root dentro de Kali.' >&2; exit 2; fi
if ip -4 route show default | grep -q .; then echo 'Se cancela: Kali tiene una ruta IPv4 por defecto.' >&2; exit 3; fi
for ns in cowrie-wan cowrie-fw cowrie-dmz cowrie-lan; do
  ip netns list | awk '{print $1}' | grep -Fxq "$ns" || { echo "Falta namespace $ns." >&2; exit 4; }
done

LAB=/home/kali/cowrie-lab-demo
COWRIE=/home/kali/cowrie
mkdir -p "$LAB/evidence/suricata" "$LAB/logs" "$LAB/private" "$LAB/saved" "$LAB/logs/rsyslog-lan-work" "$LAB/logs/rsyslog-dmz-work"
chmod 700 "$LAB/private" "$LAB/saved"
if [[ ! -e "$LAB/saved/cowrie.cfg" ]]; then cp "$COWRIE/etc/cowrie.cfg" "$LAB/saved/cowrie.cfg"; fi
if [[ ! -e "$LAB/saved/userdb.txt" ]]; then cp "$COWRIE/etc/userdb.txt" "$LAB/saved/userdb.txt"; fi
chmod 600 "$LAB/saved/cowrie.cfg" "$LAB/saved/userdb.txt"

umask 077
FAKEPASS=$(openssl rand -hex 12)
printf '%s' "$FAKEPASS" > "$LAB/private/fake-password.txt"
printf 'demo:x:%s\n' "$FAKEPASS" > "$COWRIE/etc/userdb.txt"
printf 'not-a-real-password\n%s\n' "$FAKEPASS" > "$LAB/private/hydra-wordlist.txt"
chown -R kali:kali "$LAB" "$COWRIE/etc/userdb.txt"

python3 - <<'PY'
from pathlib import Path
import re
p = Path('/home/kali/cowrie/etc/cowrie.cfg')
s = p.read_text()
def set_option(section, key, value):
    global s
    pattern = re.compile(r'(?ms)^(\[' + re.escape(section) + r'\]\s*\n)(.*?)(?=^\[|\Z)')
    m = pattern.search(s)
    if not m:
        raise SystemExit(f'No existe la sección [{section}]')
    body = m.group(2)
    line = re.compile(r'(?m)^([ \t]*' + re.escape(key) + r'[ \t]*=[ \t]*).*$')
    body2, count = line.subn(lambda x: x.group(1) + value, body, count=1)
    if count != 1:
        raise SystemExit(f'No existe {key} en [{section}]')
    s = s[:m.start(2)] + body2 + s[m.end(2):]
set_option('honeypot', 'hostname', 'srv-contabilidad')
set_option('ssh', 'listen_endpoints', 'tcp:2222:interface=0.0.0.0')
set_option('output_jsonlog', 'enabled', 'true')
set_option('output_jsonlog', 'logfile', '/home/kali/cowrie-lab-demo/logs/cowrie.json')
p.write_text(s)
PY
chown kali:kali "$COWRIE/etc/cowrie.cfg"

if pgrep -u kali -f '[/]home/kali/cowrie/cowrie-env/bin/twistd' >/dev/null; then
  runuser -u kali -- /bin/bash -lc 'cd /home/kali/cowrie && source cowrie-env/bin/activate && ./cowrie-env/bin/cowrie stop' >/dev/null 2>&1 || true
fi
ip netns exec cowrie-dmz runuser -u kali -- /bin/bash -lc 'cd /home/kali/cowrie && source cowrie-env/bin/activate && ./cowrie-env/bin/cowrie start' > "$LAB/evidence/cowrie-start.txt" 2>&1
sleep 3
ip netns exec cowrie-dmz ss -lntp | grep -E '10\.10\.20\.10:2222|0\.0\.0\.0:2222' > "$LAB/evidence/cowrie-listen.txt"

cat > "$LAB/evidence/rsyslog-receiver.conf" <<'CONF'
global(workDirectory="/home/kali/cowrie-lab-demo/logs/rsyslog-lan-work")
module(load="imtcp")
input(type="imtcp" port="514" address="10.10.30.20")
if $syslogfacility-text == 'local6' then {
  action(type="omfile" file="/home/kali/cowrie-lab-demo/logs/central-cowrie.log")
  stop
}
CONF
cat > "$LAB/evidence/rsyslog-sender.conf" <<'CONF'
global(workDirectory="/home/kali/cowrie-lab-demo/logs/rsyslog-dmz-work")
module(load="imfile")
input(type="imfile" File="/home/kali/cowrie-lab-demo/logs/cowrie.json" Tag="cowrie:" Facility="local6" Severity="info" PersistStateInterval="1" freshStartTail="on")
local6.* action(type="omfwd" target="10.10.30.20" port="514" protocol="tcp" TCP_Framing="octet-counted" action.resumeRetryCount="-1" queue.type="LinkedList" queue.filename="cowrie-forward")
CONF
rsyslogd -N1 -f "$LAB/evidence/rsyslog-receiver.conf" > "$LAB/evidence/rsyslog-receiver-check.txt" 2>&1
rsyslogd -N1 -f "$LAB/evidence/rsyslog-sender.conf" > "$LAB/evidence/rsyslog-sender-check.txt" 2>&1
ip netns exec cowrie-lan rsyslogd -n -f "$LAB/evidence/rsyslog-receiver.conf" -i "$LAB/logs/rsyslog-lan.pid" > "$LAB/logs/rsyslog-lan.out" 2>&1 &
echo $! > "$LAB/logs/rsyslog-lan.launcher.pid"
sleep 1
ip netns exec cowrie-dmz rsyslogd -n -f "$LAB/evidence/rsyslog-sender.conf" -i "$LAB/logs/rsyslog-dmz.pid" > "$LAB/logs/rsyslog-dmz.out" 2>&1 &
echo $! > "$LAB/logs/rsyslog-dmz.launcher.pid"
sleep 2
ip netns exec cowrie-lan ss -lntp | grep ':514' > "$LAB/evidence/rsyslog-listen.txt"
chown -R kali:kali "$LAB"
printf 'Cowrie y rsyslog están activos en DMZ y LAN. Credenciales ficticias en %s/private; no copiar ni mostrar.\n' "$LAB"
