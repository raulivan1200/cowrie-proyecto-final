#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then echo 'Ejecuta como root dentro de Kali.' >&2; exit 2; fi
if ip -4 route show default | grep -q .; then echo 'Se cancela: Kali tiene una ruta IPv4 por defecto.' >&2; exit 3; fi
for ns in cowrie-fw cowrie-wan cowrie-dmz cowrie-lan; do
  ip netns list | awk '{print $1}' | grep -Fxq "$ns" || { echo "Falta namespace $ns." >&2; exit 4; }
done

LAB="${COWRIE_LAB_DIR:-/home/kali/cowrie-lab-demo}"
PUB="$LAB/public"
PRIV="$LAB/private"
mkdir -p "$PUB" "$PRIV" "$LAB/sftp" "$LAB/logs"
chmod 700 "$PRIV"
if ! ip -n cowrie-lan addr show dev eth0 | grep -q '10.10.30.30/24'; then
  ip -n cowrie-lan addr add 10.10.30.30/24 dev eth0
fi
chown -R kali:kali "$PUB" "$LAB/sftp"
chmod 755 "$PUB"

if [[ ! -s "$PRIV/ca.key" ]]; then
  openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 30 \
    -subj '/CN=Cowrie Lab Private CA' \
    -addext 'basicConstraints=critical,CA:TRUE' \
    -addext 'keyUsage=critical,keyCertSign,cRLSign' \
    -keyout "$PRIV/ca.key" -out "$PUB/ca.crt" > "$LAB/evidence/ca-create.txt" 2>&1
  openssl req -new -newkey rsa:2048 -nodes -sha256 -subj '/CN=10.10.30.30' \
    -keyout "$PRIV/https.key" -out "$PRIV/https.csr" >> "$LAB/evidence/ca-create.txt" 2>&1
  cat > "$PRIV/https.ext" <<'EXT'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=IP:10.10.30.30,DNS:lab.local
EXT
  openssl x509 -req -in "$PRIV/https.csr" -CA "$PUB/ca.crt" -CAkey "$PRIV/ca.key" \
    -CAcreateserial -out "$PUB/https.crt" -days 30 -sha256 -extfile "$PRIV/https.ext" >> "$LAB/evidence/ca-create.txt" 2>&1
  openssl req -new -newkey rsa:2048 -nodes -sha256 -subj '/CN=cowrie-fw' \
    -keyout "$PRIV/vpn-server.key" -out "$PRIV/vpn-server.csr" >> "$LAB/evidence/ca-create.txt" 2>&1
  cat > "$PRIV/vpn-server.ext" <<'EXT'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=IP:192.168.10.2
EXT
  openssl x509 -req -in "$PRIV/vpn-server.csr" -CA "$PUB/ca.crt" -CAkey "$PRIV/ca.key" \
    -CAcreateserial -out "$PUB/vpn-server.crt" -days 30 -sha256 -extfile "$PRIV/vpn-server.ext" >> "$LAB/evidence/ca-create.txt" 2>&1
  openssl req -new -newkey rsa:2048 -nodes -sha256 -subj '/CN=cowrie-demo-client' \
    -keyout "$PRIV/vpn-client.key" -out "$PRIV/vpn-client.csr" >> "$LAB/evidence/ca-create.txt" 2>&1
  cat > "$PRIV/vpn-client.ext" <<'EXT'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=clientAuth
EXT
  openssl x509 -req -in "$PRIV/vpn-client.csr" -CA "$PUB/ca.crt" -CAkey "$PRIV/ca.key" \
    -CAcreateserial -out "$PUB/vpn-client.crt" -days 30 -sha256 -extfile "$PRIV/vpn-client.ext" >> "$LAB/evidence/ca-create.txt" 2>&1
  openvpn --genkey secret "$PRIV/ta.key"
  ssh-keygen -q -t ed25519 -N '' -f "$PRIV/sftp-host-ed25519"
  ssh-keygen -q -t ed25519 -N '' -f "$PRIV/sftp-client-ed25519"
fi

[[ -s "$PRIV/sftp-host-ed25519" ]] || ssh-keygen -q -t ed25519 -N '' -f "$PRIV/sftp-host-ed25519"
[[ -s "$PRIV/sftp-client-ed25519" ]] || ssh-keygen -q -t ed25519 -N '' -f "$PRIV/sftp-client-ed25519"
[[ -s "$PRIV/admin-host-ed25519" ]] || ssh-keygen -q -t ed25519 -N '' -f "$PRIV/admin-host-ed25519"
[[ -s "$PRIV/admin-client-ed25519" ]] || ssh-keygen -q -t ed25519 -N '' -f "$PRIV/admin-client-ed25519"
printf '10.10.30.30 %s\n' "$(cat "$PRIV/sftp-host-ed25519.pub")" > "$LAB/evidence/sftp-known-hosts"
cp "$PRIV/sftp-client-ed25519.pub" "$LAB/sftp/authorized_keys"
cp "$PRIV/admin-client-ed25519.pub" "$LAB/sftp/admin_authorized_keys"
printf '[10.10.20.10]:2200 %s\n' "$(cat "$PRIV/admin-host-ed25519.pub")" > "$LAB/evidence/ssh-admin-known-hosts"
ssh-keygen -lf "$PRIV/admin-host-ed25519.pub" > "$LAB/evidence/ssh-admin-host-fingerprint.txt"
chmod 600 "$PRIV"/*.key "$PRIV"/ta.key "$PRIV"/sftp-host-ed25519 "$PRIV"/sftp-client-ed25519 "$PRIV"/admin-host-ed25519 "$PRIV"/admin-client-ed25519
chmod 600 "$LAB/sftp/authorized_keys"
chmod 644 "$PUB"/*.crt

cat > "$LAB/evidence/openvpn-server.conf" <<CONF
local 192.168.10.2
port 1194
proto udp4
dev tun0
topology subnet
server 10.8.0.0 255.255.255.0
push "route 10.10.30.0 255.255.255.0"
ca $PUB/ca.crt
cert $PUB/vpn-server.crt
key $PRIV/vpn-server.key
dh none
tls-auth $PRIV/ta.key 0
keepalive 10 60
persist-key
persist-tun
verb 3
status $LAB/logs/openvpn-status.log 5
CONF
cat > "$LAB/evidence/openvpn-client.conf" <<CONF
client
dev tun0
proto udp4
remote 192.168.10.2 1194
nobind
persist-key
persist-tun
remote-cert-tls server
ca $PUB/ca.crt
cert $PUB/vpn-client.crt
key $PRIV/vpn-client.key
tls-auth $PRIV/ta.key 1
route 10.10.30.0 255.255.255.0
verb 3
CONF

cat > "$LAB/evidence/sshd-sftp.conf" <<CONF
Port 22
ListenAddress 10.10.30.30
HostKey $PRIV/sftp-host-ed25519
PidFile $LAB/logs/sshd-sftp.pid
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
AuthenticationMethods publickey
AllowTcpForwarding local
PermitOpen 10.10.30.30:443
AllowUsers kali
AuthorizedKeysFile $LAB/sftp/authorized_keys
Subsystem sftp internal-sftp
UsePAM no
StrictModes yes
LogLevel VERBOSE
CONF

cat > "$LAB/evidence/sshd-admin.conf" <<CONF
Port 2200
ListenAddress 10.10.20.10
HostKey $PRIV/admin-host-ed25519
PidFile $LAB/logs/sshd-admin.pid
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
AuthenticationMethods publickey
AllowUsers kali
AuthorizedKeysFile $LAB/sftp/admin_authorized_keys
AllowTcpForwarding no
AllowAgentForwarding no
X11Forwarding no
PermitTunnel no
PermitTTY no
UsePAM no
StrictModes yes
MaxAuthTries 2
LogLevel VERBOSE
CONF

cat > "$LAB/https_server.py" <<'PY'
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import ssl

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = b'Cowrie lab internal service over HTTPS with private CA.\n'
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, fmt, *args):
        print('%s %s' % (self.client_address[0], fmt % args), flush=True)

ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
lab = Path(__file__).resolve().parent
ctx.load_cert_chain(lab / 'public/https.crt', lab / 'private/https.key')
server = HTTPServer(('10.10.30.30', 443), Handler)
server.socket = ctx.wrap_socket(server.socket, server_side=True)
server.serve_forever()
PY

cat > "$LAB/sftp/payload.txt" <<'PAYLOAD'
Archivo de prueba del laboratorio Cowrie. No contiene datos reales.
PAYLOAD
chown kali:kali "$LAB/sftp/payload.txt" "$LAB/sftp/authorized_keys" "$LAB/https_server.py"
chmod 600 "$LAB/sftp/payload.txt" "$LAB/sftp/authorized_keys" "$LAB/sftp/admin_authorized_keys"

/usr/sbin/sshd -t -f "$LAB/evidence/sshd-sftp.conf"
/usr/sbin/sshd -t -f "$LAB/evidence/sshd-admin.conf"
openssl verify -CAfile "$PUB/ca.crt" "$PUB/https.crt" "$PUB/vpn-server.crt" "$PUB/vpn-client.crt" > "$LAB/evidence/cert-verify.txt"
openssl x509 -in "$PUB/https.crt" -noout -subject -issuer -dates -ext subjectAltName > "$LAB/evidence/https-cert-summary.txt"

if ! ip netns exec cowrie-lan ss -lnt | grep -q '10.10.30.30:443'; then
  ip netns exec cowrie-lan /usr/bin/python3 "$LAB/https_server.py" > "$LAB/logs/https-server.log" 2>&1 &
  echo $! > "$LAB/logs/https-server.launcher.pid"
fi
if ! ip netns exec cowrie-lan ss -lnt | grep -q '10.10.30.30:22'; then
  ip netns exec cowrie-lan /usr/sbin/sshd -D -f "$LAB/evidence/sshd-sftp.conf" -E "$LAB/logs/sshd-sftp.log" > /dev/null 2>&1 &
  echo $! > "$LAB/logs/sshd-sftp.launcher.pid"
fi
if ! ip netns exec cowrie-dmz ss -lnt | grep -q '10.10.20.10:2200'; then
  ip netns exec cowrie-dmz /usr/sbin/sshd -D -f "$LAB/evidence/sshd-admin.conf" -E "$LAB/logs/sshd-admin.log" > /dev/null 2>&1 &
  echo $! > "$LAB/logs/sshd-admin.launcher.pid"
fi
if ! ip netns exec cowrie-fw ss -lun | grep -q ':1194'; then
  ip netns exec cowrie-fw openvpn --config "$LAB/evidence/openvpn-server.conf" \
    --daemon --writepid "$LAB/logs/openvpn-server.pid" --log-append "$LAB/logs/openvpn-server.log"
fi
sleep 3
ip netns exec cowrie-lan ss -lntp | grep -E '10\.10\.30\.30:(22|443)' > "$LAB/evidence/lan-service-listen.txt"
ip netns exec cowrie-dmz ss -lntp | grep -E ':(2222|2200)' > "$LAB/evidence/dmz-service-listen.txt"
ip netns exec cowrie-fw ss -lunp | grep ':1194' > "$LAB/evidence/openvpn-listen.txt"
chown -R kali:kali "$LAB/public" "$LAB/evidence" "$LAB/logs" "$LAB/sftp"
chmod 700 "$PRIV"
printf 'SSH real de administración en DMZ TCP 2200, HTTPS, SFTP y OpenVPN listos en segmentos aislados. Llaves privadas permanecen en %s/private.\n' "$LAB"
