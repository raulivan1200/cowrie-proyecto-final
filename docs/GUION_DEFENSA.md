# Guion de defensa · Cowrie

Duración sugerida: 7 a 9 minutos. Este guion corresponde a la evidencia local de una VM Kali aislada.

## 1. Problema y objetivo

“El proyecto simula intentos de acceso SSH contra Cowrie para observar qué registra un honeypot y cómo se aplican controles de red. Todo el tráfico de prueba queda dentro de una VM sin conexión externa.”

## 2. Topología

“La corrida que sí ejecutamos fue una VM Kali con cuatro namespaces de red: cliente WAN, firewall, DMZ y LAN. Comparten kernel y sistema de archivos, así que no son cuatro máquinas virtuales. La guía de referencia propone cinco VMs: Kali, pfSense con Suricata y OpenVPN, Ubuntu con Cowrie, Ubuntu de servicios y Ubuntu de logs. Esta evidencia usa nftables dentro de una VM; todavía no monta las cinco.”

## 3. Acceso al señuelo

“Nmap observó TCP 22 en el firewall virtual. nftables hizo DNAT hacia Cowrie en TCP 2222. Hydra probó dos credenciales inventadas y encontró una combinación válida. Después se abrió una sesión y Cowrie respondió con una consola emulada. Los comandos no se ejecutaron en un servidor real.”

## 4. Detección y registro

“En la corrida del 8 de diciembre, Suricata guardó 62 alertas con firmas locales. Todas corresponden al origen WAN del laboratorio. No son 62 ataques ni una medida de eficacia general. Cowrie y rsyslog conservaron 25 eventos filtrados idénticos por TCP 514.”

## 5. VPN y servicio protegido

“Sin VPN, el cliente no llegó a TCP 22 ni 443 en la LAN. Con OpenVPN obtuvo una ruta por `tun0`. El túnel SSH verificó la host key y permitió solo HTTPS. La CA local validó el certificado. El SFTP recuperó el archivo de prueba con el mismo SHA-256.”

“La corrida completa terminó con código cero. La evidencia agregada, con registros filtrados, está en `docs/EVIDENCIA_CORRIDA_2026-12-08.md`.”

## 6. Límites y conclusión

“La corrida demuestra segmentación y monitoreo en una simulación local. No instalamos pfSense ni VMs independientes. El colector y los servicios LAN también comparten namespace. Cowrie y rsyslog coinciden en 25 eventos; todavía falta correlacionar los contadores de nftables con cada alerta por flujo.”

“La guía de la materia sugiere cinco máquinas: Kali en WAN, pfSense/OPNsense con OpenVPN y Suricata, Cowrie en DMZ, servicios HTTPS/SFTP en LAN y rsyslog en otra máquina LAN. No encontramos un comentario del profesor que confirme esa topología como aprobada. La corrida que presentamos sigue siendo una VM con namespaces.”

## Preguntas que puede hacer el profesor

**¿El laboratorio tiene varias computadoras?**

“La corrida tiene cuatro namespaces dentro de una VM Kali; comparten kernel y sistema de archivos. La guía recomienda cinco VMs independientes, pero aún no las implementamos en esta evidencia.”

**¿Las 62 alertas equivalen a 62 ataques detectados?**

“No. Son 62 alertas de firmas locales en una corrida. Varias pueden corresponder a paquetes de una misma interacción.”

**¿Los comandos que se ven comprometieron un servidor?**

“No. Cowrie emuló las respuestas en el honeypot. La prueba usó credenciales inventadas y no tocó servicios externos.”

**¿Qué cambiarían para tener mayor aislamiento?**

“Montar las cinco VMs que sugiere la guía, mantener OpenVPN en pfSense y repetir la matriz con evidencia separada de WAN, DMZ, servicios LAN y logs.”
