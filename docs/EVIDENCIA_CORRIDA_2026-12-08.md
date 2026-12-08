# Evidencia de la corrida integrada · 8 de diciembre de 2026

La prueba terminó con código de salida `0` dentro de una copia QA de Kali preparada para el laboratorio. La NIC externa estaba deshabilitada y Kali no tenía ruta IPv4 por defecto. La topología ejecutada usó cuatro namespaces de red dentro de una sola VM; todos comparten kernel y sistema de archivos.

## Resultados

| Prueba | Resultado observado |
|---|---|
| Nmap desde WAN | TCP 22 respondió en `192.168.10.2`; nftables aplicó DNAT a Cowrie en `10.10.20.10:2222`. |
| Hydra | Dos credenciales ficticias; una combinación válida. El usuario y la contraseña no aparecen en este informe. |
| Cowrie y rsyslog | 25 eventos filtrados en cada lado. Los archivos filtrados coincidieron byte por byte; SHA-256 `abcd62b12041fb2f1ca9652aca2021d00251d0f2095f9dc21c2890d85c213176`. |
| Suricata | 62 alertas con reglas locales; todas asociadas al origen WAN `192.168.10.50`. No son 62 ataques únicos ni una medición de eficacia general. |
| WAN sin VPN | TCP 22 y 443 hacia los servicios LAN quedaron bloqueados antes de conectar OpenVPN. |
| DMZ y LAN | La DMZ no alcanzó TCP 22/443 en LAN; sí llegó al colector rsyslog por TCP 514. |
| OpenVPN | El cliente obtuvo `10.8.0.2`; la ruta a `10.10.30.30` usó `tun0`. |
| Túnel SSH | PASS con clave de host verificada, autenticación por clave y reenvío limitado a `10.10.30.30:443`. HTTPS respondió por el túnel y validó la CA local. |
| HTTPS | El certificado local pasó la verificación de CA y el servicio respondió con el mensaje de prueba. |
| SFTP | El cliente envió y recuperó el archivo ficticio por OpenVPN; ambos SHA-256 coincidieron. |

## Qué demuestra

La corrida comprueba esta configuración y estos controles dentro de un laboratorio local aislado. La comparación entre Cowrie y rsyslog usa los 25 registros filtrados de la misma corrida; las 62 alertas de Suricata son otra medida y no se relacionan uno a uno con esos eventos.

La prueba **no** implementa pfSense ni varias VMs independientes. El firewall, Cowrie, colector y servicios se ejecutan en namespaces de una sola VM Kali. La guía del proyecto sugiere cinco VMs (Kali WAN, pfSense/OPNsense, Cowrie DMZ, servicios LAN y rsyslog LAN), pero el proyecto no conserva una confirmación escrita de que el profesor haya aprobado esa topología.

La guía también pide mover el SSH real de administración al puerto TCP 2200, conservar el TCP 22 externo para Cowrie y guardar capturas de las reglas. Esta corrida probó el DNAT WAN TCP 22 hacia Cowrie TCP 2222 y el bloqueo DMZ→LAN con nftables; no probó un SSH real en TCP 2200 ni tiene capturas de pfSense, que no se instaló. El SSH real probado para el túnel y SFTP pertenece al servicio LAN virtual.

No se incluyen llaves, contraseñas, registros crudos ni archivos `private/`. Los resultados provienen de `lab-kali-run-all.sh`; el entorno y los límites se describen en el informe técnico.
