# Defensa Cowrie // Operación QA6

Duración sugerida: 7–9 minutos. Recorrido oral alineado con las nueve láminas. Presenta la estética de sala de operaciones con claridad académica y separa el diseño objetivo de la corrida comprobada.

## 01 // Señal de entrada

«Este proyecto sigue un intento de acceso SSH desde la red WAN. La pregunta es qué ocurre con ese tráfico, qué alcanza Cowrie y qué evidencia conservamos. También verificamos el acceso remoto por VPN y los servicios protegidos. Las pruebas se ejecutaron en un laboratorio aislado.»

## 02 // Arquitectura objetivo

«El diseño objetivo usa cinco máquinas para separar funciones: Kali como cliente WAN; pfSense u OPNsense como firewall, VPN e IDS; Ubuntu con Cowrie en DMZ; un servidor de HTTPS y SFTP en LAN; y otro servidor para rsyslog. Esta es la arquitectura propuesta. La corrida QA6 no desplegó esas cinco VMs.»

## 03 // Entorno ejecutado

«Lo que sí ejecutamos fue una VM Kali con cuatro namespaces de red: cliente WAN, firewall, DMZ y LAN. Comparten kernel y sistema de archivos, así que son segmentos simulados, no máquinas independientes. Usamos nftables, Suricata y OpenVPN dentro de esta máquina.»

## 04 // Ruta y controles

«El tráfico WAN entra por TCP 22 y nftables lo redirige a Cowrie en TCP 2222. El SSH real de administración escucha en TCP 2200 y solo pasó desde LAN, con clave y host key verificadas. Desde WAN quedó bloqueado. El tráfico DMZ hacia LAN por TCP 22 y 443 también se bloqueó; Cowrie pudo enviar eventos al colector por TCP 514.»

## 05 // Telemetría

«Durante QA6, Cowrie registró dos intentos ficticios de Hydra. Suricata produjo 61 alertas de firmas locales. No representan 61 ataques únicos ni una medida general de eficacia. Cowrie y rsyslog conservaron los mismos 25 eventos filtrados; verificamos que coincidieran byte por byte.»

## 06 // Canal cifrado

«Sin OpenVPN, el cliente no llegó a los servicios LAN. Con el túnel recibió la dirección 10.8.0.2. La CA local validó HTTPS. SFTP con una clave Ed25519 recuperó el archivo de prueba con SHA-256 idéntico. También limitamos el reenvío SSH a HTTPS y verificamos la host key.»

## 07 // Alcance real

«La evidencia respalda los controles ejecutados dentro de la simulación. No instalamos pfSense ni usamos VMs Ubuntu separadas. El colector y los servicios LAN comparten namespace, y los conteos de Suricata corresponden a esta corrida. El siguiente paso técnico es desplegar las cinco máquinas y repetir allí la matriz.»

## 08 // Matriz QA6

«La matriz agrupa siete verificaciones del proyecto: topología, acceso admin, segmentación y reglas, Cowrie, VPN, IDS y evidencia de eventos. Algunas quedan verificadas en la simulación y la topología multi-VM sigue parcial. La tabla muestra el límite en cada caso; no convierte la evidencia local en una afirmación de despliegue.»

## 09 // Cierre

«La ruta observada fue: TCP 22 hacia Cowrie, controles entre segmentos, registro y correlación, y luego acceso protegido por VPN a HTTPS y SFTP. QA6 terminó con código cero dentro de una VM aislada. El video del 2 de diciembre respalda una corrida previa; no muestra la nueva prueba de SSH admin.»

## Preguntas probables

**¿El profesor ya validó una topología específica?**

«No localicé una confirmación escrita de aprobación. Nuestro diseño objetivo separa el laboratorio en cinco VMs; la corrida QA6 comprobada usó una sola Kali con namespaces. Presento ambos estados por separado.»

**¿Se ejecutó con varias máquinas virtuales?**

«No. La corrida se hizo en una VM Kali con cuatro namespaces que comparten kernel y sistema de archivos. Las cinco máquinas son el objetivo de despliegue.»

**¿Por qué se propone OpenVPN y cinco máquinas?**

«OpenVPN limita el acceso a servicios internos mediante un túnel autenticado. Separar firewall, honeypot, servicios y registros facilita comprobar las fronteras de red y reduce la mezcla de funciones. Esa arquitectura todavía debe desplegarse y probarse.»

**¿Las 61 alertas son 61 ataques detectados?**

«No. Son alertas de firmas locales durante una sola corrida; varios eventos pueden corresponder a la misma interacción. No las usamos como medida general de eficacia.»

**¿Cowrie ejecutó los comandos del atacante?**

«No. Cowrie emuló la sesión SSH. Usamos credenciales ficticias y la red de prueba no tuvo salida externa.»

**¿Qué falta para afirmar que se completó la arquitectura propuesta?**

«Desplegar las cinco VMs —incluidos pfSense u OPNsense— y repetir las pruebas entre equipos independientes. También hay que contrastar la entrega con la rúbrica vigente del curso.»

**¿Qué calificación tendrá?**

«No puedo asegurar una calificación sin la rúbrica vigente ni la evaluación docente. La evidencia QA6 cubre los controles mostrados en la presentación; la arquitectura de cinco VMs sigue pendiente.»
