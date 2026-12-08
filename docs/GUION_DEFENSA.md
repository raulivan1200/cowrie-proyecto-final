# Guion de defensa · Cowrie

Duración sugerida: 7 a 9 minutos. Este guion corresponde a la evidencia local de una VM Kali aislada.

## 1. Problema y objetivo

“El proyecto simula intentos de acceso SSH contra Cowrie para observar qué registra un honeypot y cómo se aplican controles de red. Todo el tráfico de prueba queda dentro de una VM sin conexión externa.”

## 2. Topología

“La corrida que sí ejecutamos fue una VM Kali con cuatro namespaces de red: cliente WAN, firewall, DMZ y LAN. Comparten kernel y sistema de archivos, así que no son cuatro máquinas virtuales. La guía de referencia sugiere pfSense y varias VMs; en esta evidencia usamos nftables, no pfSense.”

## 3. Acceso al señuelo

“Nmap observó TCP 22 en el firewall virtual. nftables hizo DNAT hacia Cowrie en TCP 2222. Hydra probó dos credenciales inventadas y encontró una combinación válida. Después se abrió una sesión y Cowrie respondió con una consola emulada. Los comandos no se ejecutaron en un servidor real.”

## 4. Detección y registro

“Suricata guardó 61 alertas que coinciden con dos firmas locales de demostración. La cifra describe esta corrida, no 61 ataques ni la eficacia general del IDS. Cowrie envió eventos a rsyslog por TCP 514; usamos copias filtradas para no publicar contraseñas de prueba.”

## 5. VPN y servicio protegido

“Sin VPN, el cliente no debe llegar a los servicios de LAN. Con OpenVPN puede acceder a HTTPS, cuyo certificado valida una CA privada, y a SFTP con clave. El archivo volvió con el mismo SHA-256.”

“En la revisión del 8 de diciembre añadimos un túnel SSH autenticado por clave, con host key verificada y destino limitado a HTTPS. La evidencia de ese túnel solo se presenta como resultado si pasa la nueva corrida.”

## 6. Límites y conclusión

“La evidencia demuestra segmentación y monitoreo en una simulación local. No desplegamos pfSense ni VMs independientes. El colector y los servicios LAN también comparten namespace. Para una segunda etapa separaremos hosts y correlacionaremos un mismo evento entre firewall, IDS, Cowrie y rsyslog.”

“La topología recomendada para esa segunda etapa usa cuatro VMs: Kali como cliente, pfSense con OpenVPN, Cowrie en una DMZ y un servidor LAN para HTTPS, SFTP y rsyslog. Es una propuesta de mejora; no afirmo que el profesor la haya aprobado hasta encontrar su confirmación.”

## Preguntas que puede hacer el profesor

**¿El laboratorio tiene varias computadoras?**

“La corrida actual tiene cuatro namespaces en una VM, no varias VMs. La topología multi-VM aparece como recomendación, pero no la presento como implementada.”

**¿Las 61 alertas equivalen a 61 ataques detectados?**

“No. Son alertas de reglas locales sencillas durante una corrida y pueden corresponder a varios paquetes de una sola interacción.”

**¿Los comandos que se ven comprometieron un servidor?**

“No. Cowrie emuló las respuestas en el honeypot. La prueba usó credenciales inventadas y no tocó servicios externos.”

**¿Qué cambiarían para tener mayor aislamiento?**

“Separar cliente, firewall, DMZ y LAN en VMs independientes; usar pfSense si esa es la topología requerida; y conservar las mismas pruebas con evidencia de cada segmento.”
