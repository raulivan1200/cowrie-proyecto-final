# Informe técnico final: laboratorio aislado con Cowrie

**Asignatura:** Seguridad e Integridad de Sistemas

**Proyecto:** Honeypot SSH con Cowrie, segmentación, VPN y monitoreo

**Fecha de revisión:** 8 de diciembre de 2026

**Alcance del informe:** corrida integrada en una VM Kali aislada el 8 de diciembre de 2026; se compara con el video de respaldo del 2 de diciembre.

## Resumen ejecutivo

El proyecto desarrolló un laboratorio defensivo para observar accesos SSH dirigidos a Cowrie y comprobar controles de red, VPN, registro y monitoreo. La corrida del 8 de diciembre terminó con código `0` dentro de **una VM Kali aislada**, con cuatro espacios de nombres conectados mediante pares `veth`. Se validaron el DNAT a Cowrie, los bloqueos entre WAN/DMZ y LAN, el envío de eventos a rsyslog, alertas de Suricata con firmas locales, OpenVPN, HTTPS, un túnel SSH restringido y SFTP con SHA-256 coincidente.

Los resultados comprueban esta configuración aislada. **No demuestran una instalación de pfSense ni varias máquinas virtuales independientes.** Los namespaces comparten kernel y sistema de archivos; el colector y los servicios LAN usan alias de IP en el mismo namespace. Suricata registró 62 alertas de reglas locales y Cowrie generó 25 eventos filtrados. Los eventos locales y los recibidos por rsyslog coincidieron byte por byte. Estos conteos describen la corrida, no ataques únicos ni eficacia general del IDS.

La corrida nueva también validó el bloqueo WAN→LAN previo a OpenVPN, la host key SFTP, el túnel SSH autenticado por clave y limitado a HTTPS, el certificado de la CA local y la transferencia SFTP. La salida filtrada está en `docs/EVIDENCIA_CORRIDA_2026-12-08.md`; no se incluyen llaves ni registros crudos.

## Alineación con la consigna y topología

El plan público de ICI ubica Seguridad e Integridad de Sistemas en noveno semestre y la relaciona con la formación en redes de la carrera. Ese documento no publica los resultados de aprendizaje de esta asignatura ni define la topología del proyecto. El recurso de Aula Virtual enlazado desde los materiales solicita iniciar sesión; no pude comprobar allí la rúbrica vigente ni un comentario de aprobación docente. Por eso la calificación siguiente es una estimación provisional basada en el desglose de 25 puntos anotado en los materiales del proyecto, no una nota oficial.

La [guía de referencia del proyecto](../referencias/Guia_Honeypot_Cowrie.pdf) sugiere cinco VMs: Kali en WAN; pfSense/OPNsense como firewall, NAT, Suricata y VPN; Ubuntu con Cowrie en DMZ; Ubuntu con HTTPS/SFTP en LAN; y Ubuntu para rsyslog en LAN. Esa es la topología recomendada por el material de la materia. Los archivos disponibles no demuestran que el profesor haya validado una variante específica ni que la guía equivalga a su aprobación.

### Topología ejecutada

```mermaid
flowchart LR
  subgraph K[Una VM Kali Linux aislada]
    W[WAN cliente\n192.168.10.50]
    F[Firewall nftables\nSuricata · OpenVPN\n192.168.10.2]
    D[DMZ Cowrie\n10.10.20.10:2222]
    L[LAN\nrsyslog · HTTPS · SFTP]
    W -->|SSH TCP 22| F
    F -->|DNAT TCP 2222| D
    D -->|eventos TCP 514| L
    W -.->|OpenVPN 10.8.0.0/24| F
    F -->|HTTPS/SFTP permitidos por VPN| L
  end
```

El colector `10.10.30.20:514` y los servicios `10.10.30.30:22/443` son alias en una interfaz del namespace LAN. No representan dos VMs o servidores separados.

### Topología de referencia para cerrar brechas

Para alinearse con la guía, el siguiente montaje debe usar las cinco máquinas del material, conservar OpenVPN en pfSense y separar el servidor de logs del servidor HTTPS/SFTP. La guía es una referencia de diseño, no evidencia de aprobación docente. No se montó ni se probó esta topología en la corrida actual; el recurso del curso sigue pendiente de revisar con acceso autorizado.

```mermaid
flowchart LR
  W[Kali cliente WAN\n192.168.10.50] -->|SSH TCP 22| F[pfSense\nWAN · DMZ · LAN\nSuricata · OpenVPN]
  F -->|DNAT TCP 2222| D[Ubuntu Cowrie\nDMZ 10.10.20.10]
  D -->|TCP 514| R[Ubuntu rsyslog\nLAN 10.10.30.20]
  V[Cliente OpenVPN\n10.8.0.0/24] -.->|túnel autenticado| F
  F --> S[Ubuntu servicios\nLAN 10.10.30.30\nHTTPS · SFTP]
```

## Diseño y controles

| Componente | Configuración | Propósito |
|---|---|---|
| Cowrie 3.1.10 | Commit `ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c`, usuario sin privilegios, SSH emulado en TCP 2222 | Registrar interacción de prueba sin exponer un servidor de producción |
| Firewall | nftables en `cowrie-fw`; política de entrada y forwarding restrictiva; DNAT SSH hacia Cowrie | Segmentar WAN, DMZ y LAN y limitar rutas |
| IDS | Suricata 8.0.8 sobre interfaz WAN con dos reglas locales de demostración | Observar SYN y sesiones SSH de la corrida |
| VPN | OpenVPN con certificados cliente/servidor y `tls-auth`; red `10.8.0.0/24` | Permitir acceso controlado a servicios LAN |
| HTTPS | Certificado de servidor firmado por CA local; validación con esa CA | Comprobar identidad TLS en el servicio de pruebas |
| SFTP | Acceso solo con clave Ed25519 y host key conocida | Transferir un archivo ficticio y comparar SHA-256 |
| Registro | Cowrie reenvía eventos por TCP 514 a rsyslog; las copias compartibles se filtran | Centralizar evidencia sin divulgar contraseñas del honeypot |

En la versión actual, `sshd` permite el reenvío local solo con clave y limita `PermitOpen` a `10.10.30.30:443`. El cliente verifica la clave pública del servidor antes de abrir el túnel. Cuando corras la prueba, el script guardará el resultado en `ssh-tunnel-result.txt`.

## Resultados y evidencia

| Prueba observada el 8 dic. | Resultado | Alcance |
|---|---|---|
| Nmap desde WAN | TCP 22 respondió en `192.168.10.2`; DNAT a Cowrie `10.10.20.10:2222` | Un host y un puerto del lab |
| Hydra | Dos credenciales ficticias; una combinación válida | No se usaron cuentas reales |
| Sesión Cowrie | Registró la sesión emulada y sus comandos | La consola no ejecutó comandos en el host |
| Suricata | 62 alertas de firmas locales | No equivale a 62 ataques únicos ni a cobertura general |
| Cowrie y rsyslog | 25 eventos filtrados coinciden byte por byte | Mismos registros de esta corrida; SHA-256 en el informe de evidencia |
| ACL WAN/DMZ→LAN | TCP 22/443 bloqueados antes de VPN y desde DMZ; TCP 514 permitido | Reglas nftables dentro de la VM |
| OpenVPN | Cliente obtuvo `tun0` y ruta hacia LAN | Cliente y firewall son namespaces de la misma VM |
| HTTPS | Validó certificado local directamente y por túnel SSH | Servicio interno de prueba |
| Túnel SSH | PASS con host key y reenvío restringido a HTTPS | Clave Ed25519; destino limitado por `PermitOpen` |
| SFTP | Archivo enviado y recuperado con SHA-256 idéntico | Acceso por OpenVPN y clave Ed25519 |

La corrida pasa también la matriz añadida el 8 de diciembre: el cliente WAN no accedió a TCP 22/443 de LAN antes de OpenVPN; SSH verificó la host key y abrió solo el reenvío a HTTPS; HTTPS validó la CA a través del túnel; SFTP transfirió el archivo con hash coincidente. El comando único `sudo bash scripts/lab-kali-run-all.sh` vuelve a ejecutar la matriz dentro de Kali preparada.

## Fortalezas

- El equipo mantuvo la demo aislada de redes externas y usó credenciales ficticias.
- El tráfico SSH llegó al señuelo Cowrie, no a un servidor real.
- Hay controles observables: ACL, NAT, VPN, TLS con CA local, clave SSH/SFTP, monitoreo y registro central.
- La transferencia de archivo tiene una comprobación de integridad reproducible.
- La guía y los materiales explican que la topología y las alertas locales tienen límites.

## Debilidades y acciones

- **No hay evidencia de aprobación docente de la topología.** Adjuntar la propuesta original o conseguir confirmación escrita antes de atribuirle aprobación.
- **Una sola VM y un kernel compartido.** Si la rúbrica espera varios equipos independientes, ejecutar una versión con VMs separadas y conservar evidencia de cada segmento.
- **Sin pfSense.** La implementación observada usa nftables. No decir que pfSense quedó configurado.
- **LAN colapsada.** Colector y servicios comparten namespace. Separarlos en hosts distintos para fortalecer la prueba de flujo y retorno.
- **Topología aprobada sin confirmar.** La guía describe cinco VMs y pfSense, pero no hay respuesta del profesor que confirme que ese fue el diseño aprobado.
- **Sin correlación completa de firewall e IDS.** Cowrie y rsyslog coinciden byte por byte, y Suricata observó el mismo origen WAN; falta asociar contadores de nftables y alertas por flujo/tiempo.
- **El demo web no inicia la VM.** Abre en un clic desde GitHub Pages y muestra diagramas, resultados y video. El laboratorio vivo requiere un equipo con VMware y Kali preparada.
- **Reglas IDS de laboratorio.** Describirlas como firmas locales simples y evitar conclusiones sobre tasa de detección o eficacia general.

## Estimación contra la rúbrica de 25 puntos

Esta estimación valora los materiales y la evidencia disponibles; no predice la nota del docente. El desglose de 25 puntos no pudo verificarse en Aula Virtual durante esta revisión, que mostró el inicio de sesión.

| Criterio | Máximo | Estimación actual | Razón |
|---|---:|---:|---|
| Diseño y documentación | 5 | 4 | Informe y evidencia reproducible; falta confirmar la topología aprobada |
| Infraestructura y comunicaciones | 10 | 8 | VPN, ACL, HTTPS, SSH restringido y SFTP probados; la guía sugiere cinco VMs y esta corrida usa una |
| Control y monitoreo | 5 | 5 | 25 eventos Cowrie/rsyslog idénticos y 62 alertas Suricata del mismo origen; falta correlación con nftables |
| Presentación y defensa | 5 | 4 | Deck, demo web y video listos; falta evaluar la exposición oral |
| **Total estimado** | **25** | **21/25** | **8.4/10 equivalente; estimación propia y condicional, no oficial** |

Para aspirar al puntaje máximo, el paso técnico pendiente es montar la topología de cinco VMs de la guía y repetir la matriz, si el tiempo y el entorno lo permiten. También falta confirmar si el profesor aceptó ese diseño. Practica la defensa y presenta siempre el alcance real. La página pública abre la demo en un clic, pero no arranca VMs remotas.

## Bitácora

- **1 dic. 2026:** scripts de segmentación, Cowrie, Suricata, rsyslog y pruebas integradas preparados.
- **2 dic. 2026:** video de respaldo de la VM Kali aislada.
- **7 dic. 2026:** se prepararon el video de 7:38 y un deck de apoyo a partir de esa evidencia.
- **8 dic. 2026:** la corrida QA aislada pasó las pruebas WAN, VPN, túnel SSH, HTTPS, SFTP, Cowrie, Suricata y rsyslog; se actualizaron la presentación y el informe con conteos filtrados.

## Guion de demostración

1. Mostrar la topología ejecutada y decir que son cuatro namespaces dentro de una VM.
2. Escanear únicamente `192.168.10.2:22` desde el cliente aislado y mostrar el DNAT a Cowrie.
3. Mostrar en Cowrie la sesión ficticia y señalar que la terminal es una emulación.
4. Consultar la alerta Suricata local y el evento Cowrie recibido por rsyslog.
5. Mostrar el bloqueo WAN sin VPN y luego HTTPS/SFTP por OpenVPN.
6. Mostrar el túnel SSH por OpenVPN, la host key verificada, el reenvío limitado a HTTPS y el SFTP con SHA-256 coincidente.
7. Cerrar aclarando que se ejecutó una VM con cuatro namespaces y confirmar con el profesor si esperaba VMs independientes.

## Conclusión

La corrida demuestra controles defensivos dentro de una simulación aislada de una VM. La estimación provisional es 21/25 bajo el desglose anotado en materiales previos. La rúbrica y la aprobación de topología del profesor no se pudieron comprobar; el proyecto no demuestra pfSense ni VMs independientes.

## Bibliografía

1. Universidad Autónoma de Aguascalientes. *Seguridad e Integridad de Sistemas, ICI, 9.º semestre. Consigna del proyecto final y rúbrica.* Aula Virtual: https://aulavirtual.uaa.mx/mod/resource/view.php?id=425767
2. Universidad Autónoma de Aguascalientes. *Libro de Profesiones 2024: Ingeniería en Computación Inteligente, plan de estudios.* https://www.uaa.mx/portal/wp-content/uploads/2024/02/LIBRO-DE-PROFESIONES-2024-1.pdf#page=65
3. Cowrie Project. *Cowrie Documentation: Installation.* https://docs.cowrie.org/en/stable/INSTALL.html
4. Cowrie Project. *Cowrie Documentation: Configuration.* https://docs.cowrie.org/en/stable/CONFIG.html
5. OpenVPN Inc. *OpenVPN 2.6 Manual.* https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual.html
6. Netfilter Project. *nftables wiki.* https://wiki.nftables.org/wiki-nftables/index.php/Main_Page
7. OISF. *Suricata User Guide.* https://docs.suricata.io/en/latest/
8. rsyslog. *Documentation.* https://www.rsyslog.com/doc/
9. OpenBSD. *OpenSSH sshd_config manual.* https://man.openbsd.org/sshd_config

## Archivos relacionados

- `README.md`: instrucciones y topología reproducible.
- `scripts/lab-kali-run-all.sh`: arranque ordenado de la corrida en Kali.
- `scripts/lab-kali-integration-tests.sh`: pruebas de integración, incluida la prueba de túnel SSH añadida el 8 de diciembre.
- `docs/EVIDENCIA_CORRIDA_2026-12-08.md`: resultados agregados y filtrados de la corrida completa.
- `demo/index.html`: portal local de demo que abre con `ABRIR-DEMO.bat` o `abrir-demo.sh`.
- `video/Demo_Proyecto_Final.mp4`: video de respaldo de la corrida documentada.

Las llaves privadas y los registros crudos se mantienen fuera de Git. Las salidas nuevas se deben revisar y filtrar antes de compartirlas.
