# Evidencia de la corrida integrada · 8 de diciembre de 2026

La corrida QA6 completa terminó con código `0` a las 09:01:55 UTC. Se ejecutó en una VM Kali QA con la NIC externa deshabilitada y sin ruta IPv4 por defecto. Usa cuatro namespaces para WAN, firewall, DMZ y LAN; comparten kernel y sistema de archivos.

## Resultados verificados

| Prueba | Resultado |
|---|---|
| Nmap desde WAN | TCP 22 del firewall virtual se redirigió por nftables a Cowrie en `10.10.20.10:2222`. |
| Hydra y Cowrie | Se usaron dos credenciales inventadas; Cowrie respondió con terminal emulada. |
| SSH real de administración | OpenSSH escuchó en `10.10.20.10:2200` dentro del namespace DMZ. El cliente LAN autenticó con clave, verificó la host key y ejecutó `id -un`; WAN no alcanzó TCP 2200. |
| Cowrie y rsyslog | 25 eventos filtrados por lado; los archivos coincidieron byte por byte. SHA-256: `5fbf5e8de1a439e662c8bc8896c4ede733909355fb40e00de438a8205aaa4ebc`. |
| Suricata | 61 alertas de firmas locales en esta corrida. No equivalen a 61 ataques únicos ni miden eficacia general. |
| Aislamiento DMZ→LAN | nftables bloqueó las pruebas TCP 22/443 desde DMZ; la DMZ sí alcanzó rsyslog por TCP 514. |
| VPN, HTTPS y SFTP | OpenVPN dio ruta por `tun0`; HTTPS validó la CA local; SFTP recuperó el archivo ficticio con SHA-256 coincidente. |

El volcado completo de las reglas y contadores después de las pruebas está en [`evidencia/nftables-ruleset-after-tests-2026-12-08.txt`](evidencia/nftables-ruleset-after-tests-2026-12-08.txt). También se guardaron los resultados de SSH admin, WAN y DMZ→LAN. El fingerprint público de la host key SSH admin fue `SHA256:NFmXRc1+t8tp2l/yUMdmDHrgjh1w7eL/8ZciHjc/khw`.

## Alcance y límites

La lista final de siete verificaciones de la guía tiene evidencia completa dentro de esta simulación. Eso no significa que esté montada la arquitectura recomendada: la guía propone cinco VMs y pfSense/OPNsense, mientras esta corrida usa una VM con namespaces y nftables. El SSH de administración es un proceso OpenSSH real, pero su sistema de archivos comparte la VM Kali; no demuestra aislamiento entre VMs Ubuntu. No se encontró confirmación escrita de aprobación docente ni se pudo revisar la rúbrica vigente en Aula Virtual.

No se incluyen llaves privadas, contraseñas ni registros crudos. Los materiales describen el alcance sin atribuir una calificación oficial.
