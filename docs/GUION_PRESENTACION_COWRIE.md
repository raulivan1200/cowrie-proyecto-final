# Presentación del laboratorio Cowrie

## 1. El señuelo

Montamos Cowrie como señuelo SSH para registrar intentos de acceso. La presentación sigue el camino de la conexión y muestra qué quedó en los registros.

## 2. La propuesta

El diseño plantea cinco máquinas: Kali para las pruebas, pfSense u OPNsense como firewall, Cowrie en la DMZ y dos servidores en la LAN. Así quedarían separados el señuelo, los servicios y los registros. QA6 no desplegó toda esa propuesta.

## 3. El montaje de QA6

Para esta corrida usamos una VM Kali. Ahí creamos cuatro espacios de red: WAN, firewall, DMZ y LAN. Sirvieron para probar reglas y rutas, aunque comparten el kernel y los archivos de Kali.

## 4. Por dónde pasó el tráfico

Desde WAN, el firewall recibió SSH por TCP 22 y lo redirigió a Cowrie en TCP 2222. La administración usó TCP 2200 desde LAN. WAN no llegó a ese puerto. Desde DMZ quedaron bloqueados TCP 22 y 443 de LAN, pero el envío de registros por TCP 514 sí pasó.

## 5. Qué registraron los servicios

Se probaron dos credenciales en Cowrie y el señuelo respondió con su terminal emulada. Suricata marcó 61 coincidencias con reglas locales; una conexión puede generar varias. Cowrie y rsyslog conservaron 25 eventos filtrados cada uno; los archivos coincidieron byte por byte.

## 6. La ruta por VPN

Sin VPN, el firewall bloqueó el acceso desde WAN. OpenVPN abrió una ruta por `tun0`. La CA local validó HTTPS y SFTP recuperó un archivo de prueba con el mismo SHA-256.

## 7. Lo que falta del diseño

En QA6, el colector y los servicios de LAN compartían un espacio de red. La prueba sirve para revisar rutas, reglas y envío de registros dentro de Kali; no comprueba el aislamiento entre servidores separados. Para eso faltan las cinco máquinas y repetir las pruebas entre ellas.

## 8. Dónde están las salidas

El archivo de nftables conserva las reglas y sus contadores al terminar. También guardamos resultados de SSH, bloqueos y servicios. Las copias filtradas publicadas se compararon con los archivos de la VM.

## 9. Recorrido

En la página se puede seguir la conexión WAN hacia Cowrie, la administración desde LAN, los registros y el acceso por VPN. QA6 terminó con código 0. Los resultados corresponden a una VM y cuatro espacios de red.
