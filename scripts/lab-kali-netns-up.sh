#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then
  echo 'Ejecuta este script como root dentro de Kali.' >&2
  exit 2
fi
if ip -4 route show default | grep -q .; then
  echo 'Se cancela: Kali tiene una ruta IPv4 por defecto. Desconecta cualquier NIC antes de crear el laboratorio.' >&2
  exit 3
fi

LAB="${COWRIE_LAB_DIR:-/home/kali/cowrie-lab-demo}"
WAN=cowrie-wan
FW=cowrie-fw
DMZ=cowrie-dmz
LAN=cowrie-lan
for ns in "$WAN" "$FW" "$DMZ" "$LAN"; do
  if ip netns list | awk '{print $1}' | grep -Fxq "$ns"; then
    echo "Se cancela: ya existe el namespace $ns; no se sobrescribe." >&2
    exit 4
  fi
done

mkdir -p "$LAB/evidence/suricata" "$LAB/logs" "$LAB/keys"
chown -R kali:kali "$LAB"
ip netns add "$WAN"
ip netns add "$FW"
ip netns add "$DMZ"
ip netns add "$LAN"

ip link add wan-a type veth peer name fw-wan
ip link set wan-a netns "$WAN"
ip link set fw-wan netns "$FW"
ip link add dmz-h type veth peer name fw-dmz
ip link set dmz-h netns "$DMZ"
ip link set fw-dmz netns "$FW"
ip link add lan-h type veth peer name fw-lan
ip link set lan-h netns "$LAN"
ip link set fw-lan netns "$FW"

ip -n "$WAN" link set lo up
ip -n "$WAN" addr add 192.168.10.50/24 dev wan-a
ip -n "$WAN" link set wan-a name eth0
ip -n "$WAN" link set eth0 up
ip -n "$WAN" route add default via 192.168.10.2

ip -n "$FW" link set lo up
ip -n "$FW" addr add 192.168.10.2/24 dev fw-wan
ip -n "$FW" link set fw-wan up
ip -n "$FW" addr add 10.10.20.1/24 dev fw-dmz
ip -n "$FW" link set fw-dmz up
ip -n "$FW" addr add 10.10.30.1/24 dev fw-lan
ip -n "$FW" link set fw-lan up
ip netns exec "$FW" sysctl -w net.ipv4.ip_forward=1 > "$LAB/evidence/forwarding.txt"

ip -n "$DMZ" link set lo up
ip -n "$DMZ" addr add 10.10.20.10/24 dev dmz-h
ip -n "$DMZ" link set dmz-h name eth0
ip -n "$DMZ" link set eth0 up
ip -n "$DMZ" route add default via 10.10.20.1

ip -n "$LAN" link set lo up
ip -n "$LAN" addr add 10.10.30.20/24 dev lan-h
ip -n "$LAN" link set lan-h name eth0
ip -n "$LAN" link set eth0 up
ip -n "$LAN" route add default via 10.10.30.1

ip netns exec "$FW" nft -f - <<'NFT'
flush ruleset
table inet lab_filter {
  chain input {
    type filter hook input priority filter; policy drop;
    iifname "lo" accept
    ct state established,related accept
    iifname "fw-wan" udp dport 1194 counter accept comment "OpenVPN lab only"
  }
  chain forward {
    type filter hook forward priority filter; policy drop;
    ct state established,related counter accept
    iifname "fw-wan" oifname "fw-dmz" ip daddr 10.10.20.10 tcp dport 2222 counter accept comment "WAN SSH after DNAT to Cowrie"
    iifname "fw-dmz" oifname "fw-lan" ip saddr 10.10.20.10 ip daddr 10.10.30.20 tcp dport 514 counter accept comment "Cowrie rsyslog to central collector"
    iifname "fw-lan" oifname "fw-dmz" ip saddr 10.10.30.20 ip daddr 10.10.20.10 tcp dport 2200 counter accept comment "LAN admin SSH to honeypot"
    iifname "tun0" oifname "fw-lan" ip daddr 10.10.30.30 tcp dport { 22, 443 } counter accept comment "VPN access to SFTP and HTTPS only"
    iifname "fw-dmz" oifname "fw-lan" counter drop comment "DMZ_to_LAN_block"
  }
  chain output {
    type filter hook output priority filter; policy accept;
  }
}
table ip lab_nat {
  chain prerouting {
    type nat hook prerouting priority dstnat; policy accept;
    iifname "fw-wan" ip daddr 192.168.10.2 tcp dport 22 counter dnat to 10.10.20.10:2222 comment "WAN TCP 22 to Cowrie TCP 2222"
  }
}
NFT

cat > "$LAB/evidence/local.rules" <<'RULES'
alert tcp 192.168.10.0/24 any -> 192.168.10.2 22 (msg:"COWRIE_LAB inbound SSH SYN"; flags:S; sid:2026120201; rev:1;)
alert tcp 192.168.10.0/24 any -> 192.168.10.2 22 (msg:"COWRIE_LAB SSH session"; flow:to_server,established; sid:2026120202; rev:1;)
RULES
chown -R kali:kali "$LAB"
ip netns exec "$FW" suricata -T -c /etc/suricata/suricata.yaml -i fw-wan -S "$LAB/evidence/local.rules" -l "$LAB/evidence/suricata" > "$LAB/evidence/suricata-config-test.txt" 2>&1
ip netns exec "$FW" suricata -c /etc/suricata/suricata.yaml -i fw-wan -S "$LAB/evidence/local.rules" -l "$LAB/evidence/suricata" --pidfile "$LAB/evidence/suricata.pid" -D > "$LAB/evidence/suricata-start.txt" 2>&1
sleep 2
if [[ ! -s "$LAB/evidence/suricata.pid" ]] || ! kill -0 "$(cat "$LAB/evidence/suricata.pid")"; then
  cat "$LAB/evidence/suricata-start.txt" >&2
  echo 'Suricata no quedó activa.' >&2
  exit 5
fi

{
  date -u '+UTC %Y-%m-%dT%H:%M:%SZ'
  for ns in "$WAN" "$FW" "$DMZ" "$LAN"; do
    echo "=== $ns ==="
    ip -n "$ns" -brief addr
    ip -n "$ns" route
  done
} > "$LAB/evidence/topology.txt"
ip netns exec "$FW" nft list ruleset > "$LAB/evidence/nftables-ruleset.txt"
chown -R kali:kali "$LAB"
printf 'Laboratorio aislado activo. Interfaces externas y rutas por defecto en Kali: ninguna. Evidencia: %s/evidence\n' "$LAB"
