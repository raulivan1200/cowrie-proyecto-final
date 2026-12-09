# Evidencia de la corrida integrada · 8 de diciembre de 2026

La corrida QA6 completa terminó con código `0` a las 09:01:55 UTC. Se ejecutó en una VM Kali QA con la NIC externa deshabilitada y sin ruta IPv4 por defecto. Usa cuatro namespaces para WAN, firewall, DMZ y LAN; comparten kernel y sistema de archivos.

## Resultados verificados

| Prueba | Resultado |
|---|---|
| Nmap desde WAN | TCP 22 del firewall virtual se redirigió por nftables a Cowrie en `10.10.20.10:2222`. |
| Hydra y Cowrie | Se usaron dos credenciales inventadas; Cowrie respondió con terminal emulada. |
| SSH de administración | OpenSSH escuchó en `10.10.20.10:2200` dentro del namespace DMZ. El cliente LAN entró con clave, comprobó la clave del servidor y ejecutó `id -un`. WAN no llegó a TCP 2200. |
| Cowrie y rsyslog | 25 eventos filtrados por lado; los archivos coincidieron byte por byte. SHA-256: `5fbf5e8de1a439e662c8bc8896c4ede733909355fb40e00de438a8205aaa4ebc`. |
| Suricata | Marcó 61 coincidencias con reglas locales. Una misma conexión puede generar varias; no son 61 ataques distintos. |
| Aislamiento DMZ→LAN | nftables bloqueó las pruebas TCP 22/443 desde DMZ; la DMZ sí alcanzó rsyslog por TCP 514. |
| VPN, HTTPS y SFTP | OpenVPN abrió una ruta por `tun0`; HTTPS aceptó el certificado firmado por la CA local; SFTP recuperó el archivo de prueba con el mismo SHA-256. |

El volcado completo de las reglas y contadores después de las pruebas está en [`evidencia/nftables-ruleset-after-tests-2026-12-08.txt`](evidencia/nftables-ruleset-after-tests-2026-12-08.txt). También se guardaron los resultados de SSH admin, WAN y DMZ→LAN. El fingerprint público de la host key SSH admin fue `SHA256:NFmXRc1+t8tp2l/yUMdmDHrgjh1w7eL/8ZciHjc/khw`.

Las salidas filtradas que guardó la VM están en [`evidencia/qa6-2026-12-08/`](evidencia/qa6-2026-12-08/README.md). Se copiaron desde la carpeta de evidencia de QA6 y se compararon con SHA-256. No se copiaron los registros crudos ni las llaves privadas.

## Alcance y límites

Los siete puntos de la guía tienen resultados guardados en esta corrida. La topología de cinco VMs todavía no está montada: QA6 usó una VM con namespaces y nftables. SSH de administración sí fue un proceso OpenSSH real, aunque comparte el sistema de archivos de Kali; por eso la corrida no demuestra aislamiento entre VMs Ubuntu. No encontramos una aprobación escrita del profesor ni pudimos revisar la rúbrica vigente en Aula Virtual.

No se incluyen llaves privadas, contraseñas ni registros crudos. Los materiales describen el alcance sin atribuir una calificación oficial.
