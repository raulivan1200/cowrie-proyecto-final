# Guion del video QA6

Duración prevista: 2–3 minutos. Voz: Microsoft Sabina Desktop (es-MX), sintetizada localmente. La voz es sintética y no se presenta como voz oficial de Loquendo.

La ventana de terminal se recrea para el video. Las líneas de resumen salen únicamente de la evidencia QA6 y del ruleset guardado; no son capturas originales de comandos. El clip no incluye registros crudos, contraseñas ni llaves.

## Escena 1 · Una Kali, cuatro redes

**Consulta ilustrativa:** ip netns list.
**En pantalla:** resumen documentado de la VM Kali y sus cuatro espacios: WAN, firewall, DMZ y LAN. El kernel y el sistema de archivos son compartidos.
**Voz:** «QA6 corrió en una VM Kali. Dentro usamos cuatro espacios de red: WAN, firewall, DMZ y LAN. Comparten el kernel y los archivos del sistema. Todo quedó en una sola máquina.»
**Fuente:** docs/EVIDENCIA_CORRIDA_2026-12-08.md.

## Escena 2 · Redirección y límites

**Consulta ilustrativa:** cat docs/evidencia/nftables-ruleset-after-tests-2026-12-08.txt.
**En pantalla:** resumen de tres reglas y sus contadores posteriores a las pruebas. WAN llegó a Cowrie en TCP 2222; DMZ envió los eventos a rsyslog por TCP 514 y quedó bloqueada hacia otros puertos de LAN. La administración en TCP 2200 solo respondió desde LAN.
**Voz:** «Las reglas redirigieron el TCP 22 de WAN a Cowrie, en la DMZ por el puerto 2222. El señuelo respondió con una terminal emulada. El cliente de LAN se autenticó por TCP 2200 con clave. Desde WAN no se alcanzó ese puerto. Desde DMZ, nftables bloqueó TCP 22 y 443 hacia LAN. A WAN le dijeron: joven, por aquí no.»
**Fuente:** docs/evidencia/nftables-ruleset-after-tests-2026-12-08.txt y docs/EVIDENCIA_CORRIDA_2026-12-08.md.

## Escena 3 · Eventos y alertas

**Consulta ilustrativa:** cat docs/EVIDENCIA_CORRIDA_2026-12-08.md.
**En pantalla:** 25 eventos filtrados por lado, comparación byte por byte y SHA-256 documentado; 61 alertas de firmas locales de Suricata.
**Voz:** «Cowrie y rsyslog guardaron 25 eventos filtrados por lado. Los archivos coincidieron byte por byte; la huella SHA-256 está en la evidencia. En QA6, Suricata registró 61 alertas de firmas locales.»
**Fuente:** docs/EVIDENCIA_CORRIDA_2026-12-08.md.

## Escena 4 · VPN, HTTPS y SFTP

**Consulta ilustrativa:** cat docs/EVIDENCIA_CORRIDA_2026-12-08.md.
**En pantalla:** ruta OpenVPN por tun0, CA local validada y archivo ficticio recuperado por SFTP con SHA-256 coincidente.
**Voz:** «OpenVPN abrió una ruta por tun0. La CA local validó el certificado HTTPS. SFTP recuperó el archivo ficticio con el mismo SHA-256. El archivo llegó entero; el hash hizo de recibo.»
**Fuente:** docs/EVIDENCIA_CORRIDA_2026-12-08.md.

## Escena 5 · Alcance y cierre

**En pantalla:** una VM Kali con cuatro espacios de red, frente a una propuesta de cinco máquinas que no se montó. Se indica que la terminal es una recreación visual basada en la evidencia.
**Voz:** «QA6 se hizo en una VM Kali con cuatro espacios de red. La propuesta de cinco máquinas no se ejecutó. El video recrea la terminal con datos del informe y las reglas guardadas; las líneas son resúmenes, no capturas originales. En la página puedes avanzar con los botones o reproducir el recorrido completo.»
**Fuente:** docs/EVIDENCIA_CORRIDA_2026-12-08.md.
