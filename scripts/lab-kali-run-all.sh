#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
LAB="${COWRIE_LAB_DIR:-/home/kali/cowrie-lab-demo}"
export COWRIE_LAB_DIR="$LAB"
COWRIE=/home/kali/cowrie

if [[ "$EUID" -ne 0 ]]; then
  exec sudo -E bash "$ROOT/scripts/lab-kali-run-all.sh" "$@"
fi

missing=()
for command in ip nft suricata rsyslogd openvpn openssl sshd nmap hydra curl sftp nc; do
  command -v "$command" >/dev/null 2>&1 || missing+=("$command")
done
if ((${#missing[@]})); then
  printf 'Faltan herramientas: %s\n' "${missing[*]}" >&2
  printf 'Instálalas en Kali con: sudo apt install -y git python3-venv python3-dev python3-paramiko libssl-dev libffi-dev build-essential nftables iproute2 suricata rsyslog openvpn openssh-server openssl nmap hydra curl netcat-openbsd\n' >&2
  exit 2
fi
if [[ ! -x "$COWRIE/cowrie-env/bin/cowrie" ]]; then
  echo "No encuentro Cowrie instalado en $COWRIE. Sigue la sección Preparar Kali del README.md." >&2
  exit 3
fi
if ip -4 route show default | grep -q .; then
  echo 'Se cancela: Kali tiene una ruta IPv4 por defecto. Desconecta la NIC externa antes de iniciar el laboratorio.' >&2
  exit 4
fi

echo '1/4 · Creando las redes privadas del laboratorio'
bash "$ROOT/scripts/lab-kali-netns-up.sh"
echo '2/4 · Iniciando Cowrie, Suricata y rsyslog'
bash "$ROOT/scripts/lab-kali-services-up.sh"
echo '3/4 · Iniciando OpenVPN, HTTPS y SFTP'
bash "$ROOT/scripts/lab-kali-optional-services-up.sh"
echo '4/4 · Ejecutando la matriz de pruebas'
bash "$ROOT/scripts/lab-kali-integration-tests.sh"
printf '\nLaboratorio listo. Evidencia: %s/evidence\n' "$LAB"
