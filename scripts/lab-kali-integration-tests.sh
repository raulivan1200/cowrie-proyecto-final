#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then echo 'Ejecuta como root dentro de Kali.' >&2; exit 2; fi
if ip -4 route show default | grep -q .; then echo 'Se cancela: la interfaz principal de Kali tiene una ruta externa.' >&2; exit 3; fi
LAB="${COWRIE_LAB_DIR:-/home/kali/cowrie-lab-demo}"
EVIDENCE="$LAB/evidence"
PRIVATE="$LAB/private"
FAKEPASS="$PRIVATE/fake-password.txt"
WORDLIST="$PRIVATE/hydra-wordlist.txt"

ip netns exec cowrie-wan ip route get 192.168.10.2 > "$EVIDENCE/target-route.txt"
if [[ ! -s "$EVIDENCE/nmap-wan-ssh.txt" ]]; then
  ip netns exec cowrie-wan nmap -n -Pn -sS -sV -p 22 192.168.10.2 -oN "$EVIDENCE/nmap-wan-ssh.txt" --reason --max-retries 1 --host-timeout 20s > "$PRIVATE/nmap-console.txt" 2>&1
fi

if [[ ! -s "$PRIVATE/hydra-raw.txt" ]]; then
  ip netns exec cowrie-wan hydra -l demo -P "$WORDLIST" -t 1 -f ssh://192.168.10.2:22 > "$PRIVATE/hydra-raw.txt" 2>&1 || true
fi
python3 - "$PRIVATE/hydra-raw.txt" "$EVIDENCE/hydra-resumen.txt" <<'PY'
from pathlib import Path
import re, sys
raw = Path(sys.argv[1]).read_text(errors='replace').lower()
match = re.search(r'(\d+)\s+valid password found', raw)
count = int(match.group(1)) if match else 0
Path(sys.argv[2]).write_text(
    'Tool: Hydra 9.7\nTarget: 192.168.10.2:22 (isolated WAN)\n'
    'List: two fictitious passwords; one task; stop at first success\n'
    f'Valid matches: {count}; username and password redacted.\n'
)
if count != 1:
    raise SystemExit('Hydra did not record exactly one valid match.')
PY
ip netns exec cowrie-wan python3 - "$FAKEPASS" "$EVIDENCE/ssh-interactive.txt" <<'PY'
from pathlib import Path
import sys, time, paramiko
password = Path(sys.argv[1]).read_text()
out = Path(sys.argv[2])
client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
client.connect('192.168.10.2', port=22, username='demo', password=password,
               look_for_keys=False, allow_agent=False, timeout=10,
               banner_timeout=10, auth_timeout=10)
channel = client.invoke_shell(width=120, height=30)
channel.settimeout(1)
def drain(duration):
    end = time.time() + duration
    data = bytearray()
    while time.time() < end:
        try:
            if channel.recv_ready():
                data.extend(channel.recv(65535))
            else:
                time.sleep(0.1)
        except Exception:
            time.sleep(0.1)
    return bytes(data)
chunks = [drain(1.0)]
for command in ('ls', 'whoami', 'cat /etc/passwd', 'uname -a'):
    channel.send(command + '\n')
    chunks.append(drain(0.7))
channel.send('exit\n')
chunks.append(drain(0.3))
client.close()
out.write_bytes(b''.join(chunks))
PY

# Rechazos que deben ocurrir antes de conectar OpenVPN.
for port in 22 443 2200; do
  if [[ "$port" -eq 2200 ]]; then
    target=10.10.20.10
  else
    target=10.10.30.30
  fi
  if ip netns exec cowrie-wan nc -z -w 2 "$target" "$port" > "$PRIVATE/direct-wan-$port.txt" 2>&1; then
    echo "FAIL: WAN llegó a TCP $port sin OpenVPN." > "$EVIDENCE/wan-to-lan-block.txt"
    exit 10
  fi
done
printf 'PASS: WAN no llegó a TCP 22 (SFTP) ni TCP 443 (HTTPS) en LAN y tampoco a TCP 2200 (SSH admin) en DMZ.\n' > "$EVIDENCE/wan-to-lan-block.txt"
if ip netns exec cowrie-dmz nc -z -w 2 10.10.30.30 443 > "$PRIVATE/dmz-https.txt" 2>&1; then
  echo 'FAIL: DMZ alcanzó HTTPS en LAN.' > "$EVIDENCE/dmz-to-lan-block.txt"
  exit 11
else
  printf 'PASS: DMZ a LAN TCP 443 bloqueado por nftables.\n' > "$EVIDENCE/dmz-to-lan-block.txt"
fi
if ip netns exec cowrie-dmz nc -z -w 2 10.10.30.30 22 > "$PRIVATE/dmz-sftp.txt" 2>&1; then
  echo 'FAIL: DMZ alcanzó SFTP en LAN.' >> "$EVIDENCE/dmz-to-lan-block.txt"
  exit 12
else
  printf 'PASS: DMZ a LAN TCP 22 bloqueado por nftables.\n' >> "$EVIDENCE/dmz-to-lan-block.txt"
fi
if ! ip netns exec cowrie-dmz nc -z -w 2 10.10.30.20 514 > "$PRIVATE/dmz-rsyslog.txt" 2>&1; then
  echo 'FAIL: DMZ no llegó al colector TCP 514 permitido.' > "$EVIDENCE/dmz-to-rsyslog.txt"
  exit 13
fi
printf 'PASS: Cowrie DMZ llega al colector rsyslog 10.10.30.20:514/TCP.\n' > "$EVIDENCE/dmz-to-rsyslog.txt"

if ! ip netns exec cowrie-wan pgrep -af 'openvpn.*openvpn-client.conf' >/dev/null 2>&1; then
  ip netns exec cowrie-wan openvpn --config "$EVIDENCE/openvpn-client.conf" \
    --daemon --writepid "$LAB/logs/openvpn-client.pid" --log-append "$LAB/logs/openvpn-client.log"
fi
connected=0
for _ in $(seq 1 20); do
  if ip netns exec cowrie-wan ip route get 10.10.30.30 2>/dev/null | grep -q 'dev tun0'; then connected=1; break; fi
  sleep 1
done
if [[ "$connected" -ne 1 ]]; then
  echo 'FAIL: OpenVPN no creó una ruta hacia la LAN.' > "$EVIDENCE/openvpn-client-check.txt"
  tail -40 "$LAB/logs/openvpn-client.log" >> "$EVIDENCE/openvpn-client-check.txt" 2>&1 || true
  exit 14
fi
ip netns exec cowrie-wan ip -brief addr show tun0 > "$EVIDENCE/openvpn-client-check.txt"
ip netns exec cowrie-wan ip route get 10.10.30.30 >> "$EVIDENCE/openvpn-client-check.txt"

if ! ip netns exec cowrie-lan ssh -T -p 2200 -i "$PRIVATE/admin-client-ed25519" \
  -o BatchMode=yes -o StrictHostKeyChecking=yes \
  -o "UserKnownHostsFile=$EVIDENCE/ssh-admin-known-hosts" \
  -o GlobalKnownHostsFile=/dev/null -o PasswordAuthentication=no \
  -o KbdInteractiveAuthentication=no -o ConnectTimeout=5 -o LogLevel=ERROR \
  kali@10.10.20.10 'echo COWRIE_ADMIN_SSH_OK; id -un' \
  > "$EVIDENCE/ssh-admin-result.txt" 2> "$PRIVATE/ssh-admin-client.log"; then
  {
    echo 'FAIL: SSH real de administración no autenticó por TCP 2200 desde LAN hacia el honeypot DMZ.'
    tail -n 5 "$PRIVATE/ssh-admin-client.log" 2>/dev/null || true
  } > "$EVIDENCE/ssh-admin-result.txt"
  exit 20
fi
if ! grep -qx 'COWRIE_ADMIN_SSH_OK' "$EVIDENCE/ssh-admin-result.txt" || ! grep -qx 'kali' "$EVIDENCE/ssh-admin-result.txt"; then
  echo 'FAIL: SSH TCP 2200 no devolvió el marcador y usuario esperados.' > "$EVIDENCE/ssh-admin-result.txt"
  exit 20
fi
printf 'PASS: SSH real de administración en TCP 2200 desde la LAN hacia el honeypot en DMZ, con clave y host key verificadas.\n' > "$EVIDENCE/ssh-admin-result.txt"

ip netns exec cowrie-wan curl --noproxy '*' --cacert "$LAB/public/ca.crt" \
  --resolve lab.local:443:10.10.30.30 --fail --silent --show-error \
  https://lab.local/ > "$EVIDENCE/https-response.txt"

# Túnel SSH autenticado por clave y con host key verificada; solo reenvía HTTPS.
SSH_TUNNEL_CONTROL="$PRIVATE/ssh-tunnel-control"
stop_ssh_tunnel() {
  if [[ -S "$SSH_TUNNEL_CONTROL" ]]; then
    ip netns exec cowrie-wan ssh -p 22 -S "$SSH_TUNNEL_CONTROL" -O exit \
      -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$EVIDENCE/sftp-known-hosts" \
      -o GlobalKnownHostsFile=/dev/null \
      -i "$PRIVATE/sftp-client-ed25519" kali@10.10.30.30 >/dev/null 2>&1 || true
  fi
}
trap stop_ssh_tunnel EXIT
set +e
ip netns exec cowrie-wan ssh -p 22 -f -M -N -S "$SSH_TUNNEL_CONTROL" \
  -o ControlPersist=2m -o BatchMode=yes -o ExitOnForwardFailure=yes \
  -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$EVIDENCE/sftp-known-hosts" \
  -o GlobalKnownHostsFile=/dev/null \
  -i "$PRIVATE/sftp-client-ed25519" \
  -L 127.0.0.1:8443:10.10.30.30:443 kali@10.10.30.30 \
  > "$PRIVATE/ssh-tunnel.log" 2>&1
ssh_tunnel_status=$?
set -e
if [[ "$ssh_tunnel_status" -ne 0 ]]; then
  {
    echo "FAIL: SSH tunnel startup returned $ssh_tunnel_status."
    grep -E 'Host key verification failed|Permission denied|Connection refused|open failed|administratively prohibited|Could not' \
      "$PRIVATE/ssh-tunnel.log" | tail -n 5 || true
    echo 'Expected SFTP host key fingerprint:'
    ssh-keygen -lf "$PRIVATE/sftp-host-ed25519.pub" 2>/dev/null || true
    echo 'Host keys presented by the internal SFTP service:'
    ip netns exec cowrie-wan ssh-keyscan -T 3 -p 22 10.10.30.30 2>/dev/null | ssh-keygen -lf - 2>/dev/null || true
  } > "$EVIDENCE/ssh-tunnel-result.txt"
  exit 18
fi
tunnel_ready=0
for _ in $(seq 1 10); do
  if ip netns exec cowrie-wan ss -lnt | grep -q '127.0.0.1:8443'; then tunnel_ready=1; break; fi
  sleep 1
done
if [[ "$tunnel_ready" -ne 1 ]]; then
  echo 'FAIL: SSH no abrió el reenvío local 127.0.0.1:8443.' > "$EVIDENCE/ssh-tunnel-result.txt"
  exit 18
fi
if ! ip netns exec cowrie-wan curl --noproxy '*' --cacert "$LAB/public/ca.crt" \
  --connect-to 'lab.local:443:127.0.0.1:8443' --fail --silent --show-error \
  https://lab.local/ > "$EVIDENCE/ssh-tunnel-response.txt"; then
  echo 'FAIL: HTTPS no respondió a través del túnel SSH autenticado.' > "$EVIDENCE/ssh-tunnel-result.txt"
  exit 19
fi
printf 'PASS: SSH por OpenVPN, host key verificada, reenvío limitado a HTTPS y CA validada.\n' \
  > "$EVIDENCE/ssh-tunnel-result.txt"
stop_ssh_tunnel
trap - EXIT

printf 'put /tmp/cowrie-payload.txt %s/sftp/uploaded.txt\nget %s/sftp/uploaded.txt /tmp/cowrie-payload-returned.txt\n' "$LAB" "$LAB" \
  > "$EVIDENCE/sftp-batch.txt"
cp "$LAB/sftp/payload.txt" /tmp/cowrie-payload.txt
ip netns exec cowrie-wan sftp -b "$EVIDENCE/sftp-batch.txt" \
  -i "$PRIVATE/sftp-client-ed25519" -P 22 -o BatchMode=yes \
  -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$EVIDENCE/sftp-known-hosts" \
  -o GlobalKnownHostsFile=/dev/null \
  -o LogLevel=ERROR kali@10.10.30.30 > "$EVIDENCE/sftp-transfer.txt" 2>&1
sha256sum /tmp/cowrie-payload.txt /tmp/cowrie-payload-returned.txt > "$EVIDENCE/sftp-sha256.txt"
if ! cmp -s /tmp/cowrie-payload.txt /tmp/cowrie-payload-returned.txt; then
  echo 'FAIL: los hashes del archivo SFTP no coinciden.' >&2
  exit 15
fi
printf 'PASS: carga y descarga SFTP por OpenVPN; SHA-256 idéntico.\n' > "$EVIDENCE/sftp-result.txt"

for _ in $(seq 1 20); do
  if [[ -s "$LAB/logs/central-cowrie.log" ]] && grep -q 'cowrie.login' "$LAB/logs/central-cowrie.log"; then break; fi
  sleep 1
done
python3 - "$LAB/logs/cowrie.json" "$LAB/logs/central-cowrie.log" "$EVIDENCE/cowrie-events-filtered.jsonl" "$EVIDENCE/central-cowrie-events-filtered.jsonl" <<'PY'
from pathlib import Path
import json, sys
allowed = ('timestamp','eventid','src_ip','dst_ip','session','username','input','sensor')
def clean(obj):
    return {key: obj[key] for key in allowed if key in obj}
def write_local(src, dst, strip_syslog=False):
    out=[]
    if not src.exists():
        Path(dst).write_text('')
        return
    for line in src.read_text(errors='replace').splitlines():
        candidate=line
        if strip_syslog:
            idx=candidate.find('{')
            if idx < 0: continue
            candidate=candidate[idx:]
        try: obj=json.loads(candidate)
        except Exception: continue
        out.append(json.dumps(clean(obj), ensure_ascii=False))
    Path(dst).write_text('\n'.join(out) + ('\n' if out else ''))
write_local(Path(sys.argv[1]), sys.argv[3])
write_local(Path(sys.argv[2]), sys.argv[4], True)
PY

python3 - "$LAB/evidence/suricata/eve.json" "$EVIDENCE/suricata-alerts-filtered.jsonl" <<'PY'
from pathlib import Path
import json, sys
allowed=('timestamp','src_ip','src_port','dest_ip','dest_port','proto')
out=[]
for line in Path(sys.argv[1]).read_text(errors='replace').splitlines():
    try: event=json.loads(line)
    except Exception: continue
    if event.get('event_type') != 'alert': continue
    alert=event.get('alert',{})
    row={k:event[k] for k in allowed if k in event}
    row.update(signature=alert.get('signature'), signature_id=alert.get('signature_id'), severity=alert.get('severity'))
    out.append(json.dumps(row, ensure_ascii=False))
Path(sys.argv[2]).write_text('\n'.join(out)+('\n' if out else ''))
PY

ip netns exec cowrie-fw nft list ruleset > "$EVIDENCE/nftables-ruleset-after-tests.txt"
if [[ ! -s "$EVIDENCE/central-cowrie-events-filtered.jsonl" ]]; then
  echo 'FAIL: rsyslog no recibió eventos filtrables.' >&2
  exit 16
fi
if [[ ! -s "$EVIDENCE/suricata-alerts-filtered.jsonl" ]]; then
  echo 'FAIL: Suricata no generó alertas para el tráfico observado.' >&2
  exit 17
fi
{
  date -u '+UTC %Y-%m-%dT%H:%M:%SZ'
  echo 'Nmap, Hydra, SSH interactivo, ACL, rsyslog, OpenVPN, túnel SSH, HTTPS y SFTP desde cowrie-wan; SSH de administración TCP 2200 desde cowrie-lan.'
  echo 'Sin interfaces externas ni ruta por defecto en la VM Kali.'
} > "$EVIDENCE/integration-run.txt"
chown -R kali:kali "$EVIDENCE"
printf 'Integración verificada. Credenciales y registros en bruto permanecen en %s/private y %s/logs.\n' "$LAB" "$LAB"
