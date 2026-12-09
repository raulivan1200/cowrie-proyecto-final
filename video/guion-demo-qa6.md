# Guion del video QA6

La captura muestra una consola virtual de Kali abierta con `openvt` dentro de la VM. `scripts/demo-terminal-qa6.sh` ejecuta consultas de solo lectura sobre los archivos guardados en `/home/kali/cowrie-lab-qa6-20261208/evidence/`. VMware toma los cuadros directamente de la pantalla. El guion no vuelve a ejecutar las pruebas de red.

## Comandos

1. `ip netns list`
2. `cat "$evidence/topology.txt"`
3. `cat "$evidence/integration-run.txt"`
4. `cat "$evidence/nftables-ruleset-after-tests.txt"`
5. Consulta del bloqueo WAN→LAN.
6. Consulta del bloqueo DMZ→LAN.
7. Resultado de SSH de administración desde LAN.
8. Servicios que escuchaban en DMZ.
9. Servicios que escuchaban en LAN.

## Voz

Esta es la terminal de Kali que se usó en QA6. El primer comando lista WAN, firewall, DMZ y LAN. Los cuatro espacios comparten el kernel de la VM.

El archivo de topología muestra las interfaces. La tarjeta externa de Kali quedó deshabilitada. QA6 terminó el 8 de diciembre a las 09:01:55 UTC.

El firewall redirigió TCP 22 desde WAN a Cowrie por TCP 2222. WAN no llegó a TCP 22, 443 ni al puerto 2200. DMZ tampoco llegó a TCP 22 ni 443 de LAN, pero sí envió eventos al colector por TCP 514.

El cliente de LAN entró por SSH con su llave y verificó la clave del servidor. WAN no llegó al puerto 2200. Aquí no entra cualquiera. Cowrie escuchaba en DMZ por TCP 2222; SSH de administración, por TCP 2200. En LAN estaban HTTPS por 443 y SSH por 22.

Los archivos de Cowrie y rsyslog guardan 25 eventos filtrados cada uno y coinciden byte por byte. Suricata marcó 61 coincidencias con reglas locales; no son 61 ataques distintos. También se probaron OpenVPN, HTTPS y SFTP.

La propuesta contempla cinco máquinas. QA6 se corrió en una sola VM con cuatro espacios de red.
