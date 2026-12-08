# Guion de defensa · Cowrie

Duración sugerida: 7 a 9 minutos. Este guion corresponde a la evidencia local de una VM Kali aislada.

## 1. Problema y objetivo

“El proyecto simula intentos de acceso SSH contra Cowrie para observar qué registra un honeypot y cómo se aplican controles de red. Todo el tráfico de prueba queda dentro de una VM sin conexión externa.”

## 2. Topología

“La corrida que sí ejecutamos fue una VM Kali con cuatro namespaces de red: cliente WAN, firewall, DMZ y LAN. Comparten kernel y sistema de archivos, así que no son cuatro máquinas virtuales. La guía de referencia propone cinco VMs: Kali, pfSense con Suricata y OpenVPN, Ubuntu con Cowrie, Ubuntu de servicios y Ubuntu de logs. Esta evidencia usa nftables dentro de una VM; todavía no monta las cinco.”

## 3. Acceso al señuelo

“Nmap observó TCP 22 en el firewall virtual. nftables hizo DNAT hacia Cowrie en TCP 2222. Hydra probó dos credenciales inventadas y encontró una combinación válida. Después se abrió una sesión y Cowrie respondió con una consola emulada. Los comandos no se ejecutaron en un servidor real.”

## 4. Detección y registro

“En la corrida QA6 del 8 de diciembre, Suricata guardó 61 alertas con firmas locales. No equivalen a 61 ataques ni miden eficacia general. Cowrie y rsyslog conservaron 25 eventos filtrados idénticos por TCP 514.”

## 5. VPN y servicio protegido

“Sin VPN, el cliente no llegó a TCP 22 ni 443 en la LAN. Con OpenVPN obtuvo una ruta por `tun0`. El túnel SSH verificó la host key y permitió solo HTTPS. La CA local validó el certificado. El SFTP recuperó el archivo de prueba con el mismo SHA-256.”

“También probamos el SSH real de administración en TCP 2200, en el honeypot de la DMZ. Un cliente de LAN autenticó por clave y verificó la host key; desde WAN el puerto quedó bloqueado. El TCP 22 externo sigue llegando a Cowrie en TCP 2222.”

“La corrida completa terminó con código cero. La evidencia agregada, con registros filtrados, está en `docs/EVIDENCIA_CORRIDA_2026-12-08.md`.”

## 6. Límites y conclusión

“La corrida demuestra segmentación y monitoreo en una simulación local. No instalamos pfSense ni VMs independientes. Los namespaces comparten kernel y sistema de archivos. La lista final de siete verificaciones tiene evidencia en esta simulación, pero eso no prueba la arquitectura de cinco máquinas que recomienda la guía.”

“La guía de la materia sugiere cinco máquinas: Kali en WAN, pfSense/OPNsense con OpenVPN y Suricata, Cowrie en DMZ, servicios HTTPS/SFTP en LAN y rsyslog en otra máquina LAN. La corrida que presentamos sigue siendo una VM con namespaces; no encontramos confirmación escrita de que el profesor haya aprobado esta u otra topología.”

## Preguntas que puede hacer el profesor

**¿El laboratorio tiene varias computadoras?**

“La corrida tiene cuatro namespaces dentro de una VM Kali; comparten kernel y sistema de archivos. La guía recomienda cinco VMs independientes, pero aún no las implementamos en esta evidencia.”

**¿Qué topología recomendó la guía del proyecto?**

“Cinco VMs: Kali en WAN; pfSense u OPNsense con firewall, Suricata y OpenVPN; Cowrie en DMZ; un servidor HTTPS/SFTP en LAN; y rsyslog en otra VM de LAN. No encontramos un mensaje del profesor que confirme que esa fuera la topología aprobada. OpenVPN y las cinco máquinas están en la propuesta de cierre; esta corrida todavía usa namespaces en Kali.”

**¿Qué puntos de la lista final faltan?**

“Los siete puntos de la lista final tienen evidencia dentro de la simulación: incluye SSH admin TCP 2200 desde LAN, TCP 22 externo hacia Cowrie, bloqueo DMZ→LAN y un snapshot de reglas nftables. La brecha grande sigue siendo de arquitectura: la guía recomienda cinco VMs y pfSense/OPNsense; probamos una Kali con namespaces.”

**¿Qué calificación tiene?**

“No damos una nota sobre 10 porque no pudimos revisar la rúbrica vigente en Aula Virtual. La lista final de la guía tiene siete puntos con evidencia dentro de la simulación, pero la topología de cinco VMs sugerida no está montada. La calificación final depende del profesor.”

**¿Las 61 alertas equivalen a 61 ataques detectados?**

“No. Son 61 alertas de firmas locales en una corrida. Varias pueden corresponder a paquetes de una misma interacción.”

**¿Los comandos que se ven comprometieron un servidor?**

“No. Cowrie emuló las respuestas en el honeypot. La prueba usó credenciales inventadas y no tocó servicios externos.”

**¿Qué cambiaríamos para cumplir mejor la guía?**

“Montar las cinco VMs sugeridas, dejar OpenVPN y Suricata en pfSense u OPNsense y repetir la matriz con pruebas y evidencias por equipo. En la simulación actual el SSH admin TCP 2200 ya funciona desde LAN y WAN no lo alcanza.”
