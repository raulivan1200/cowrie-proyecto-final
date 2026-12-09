# Informe técnico final: laboratorio aislado con Cowrie

**Asignatura:** Seguridad e Integridad de Sistemas

**Proyecto:** Honeypot SSH con Cowrie, segmentación, VPN y monitoreo

**Fecha de revisión:** 8 de diciembre de 2026

**Alcance del informe:** corrida integrada en una VM Kali aislada el 8 de diciembre de 2026; se compara con el video de respaldo del 2 de diciembre.

## Resumen ejecutivo

El proyecto desarrolló un laboratorio defensivo para observar accesos SSH dirigidos a Cowrie y comprobar controles de red, VPN, registro y monitoreo. La corrida QA6 del 8 de diciembre terminó con código `0` dentro de **una VM Kali aislada**, con cuatro espacios de nombres conectados mediante pares `veth`. Además del DNAT, VPN, HTTPS, SFTP y registro central, se probó SSH real de administración en TCP 2200 desde LAN hacia el honeypot DMZ y el bloqueo de WAN a ese puerto.

Los resultados comprueban esta configuración aislada. **No demuestran una instalación de pfSense ni varias máquinas virtuales independientes.** Los namespaces comparten kernel y sistema de archivos; el colector y los servicios LAN usan alias de IP en el mismo namespace. Suricata registró 61 alertas de reglas locales y Cowrie generó 25 eventos filtrados. Los eventos locales y los recibidos por rsyslog coincidieron byte por byte. Estos conteos describen esta corrida, no ataques únicos ni eficacia general del IDS.

La corrida QA6 validó también la host key del SSH admin, el bloqueo WAN→TCP 2200, el bloqueo DMZ→LAN, el túnel SSH autenticado por clave y limitado a HTTPS, el certificado de la CA local y la transferencia SFTP. El volcado nftables posterior a las pruebas se guardó como evidencia. Los resultados agregados están en `docs/EVIDENCIA_CORRIDA_2026-12-08.md`; no se incluyen llaves ni registros crudos.

## Alineación con la carrera y la guía del proyecto

El [plan público de Ingeniería en Computación Inteligente de la UAA](https://www.uaa.mx/portal/wp-content/uploads/2024/02/LIBRO-DE-PROFESIONES-2024-1.pdf#page=65) ubica Seguridad e Integridad de Sistemas en noveno semestre. El catálogo del [Departamento de Sistemas Electrónicos](https://dse.ccbas.uaa.mx/carreras-apoyadas/) la registra con siete créditos en la academia de Redes y Sistemas Distribuidos. Esos documentos ubican la asignatura dentro del plan, pero no publican sus resultados de aprendizaje ni la rúbrica vigente.

La [guía del proyecto](../referencias/Guia_Honeypot_Cowrie.pdf) sí especifica el trabajo esperado: un honeypot Cowrie aislado en DMZ, firewall y ACL, VPN, Suricata, bitácoras centralizadas, pruebas contra el montaje y evidencia. Recomienda cinco máquinas virtuales y termina con una lista de siete verificaciones. No se encontró una indicación escrita que confirme que el profesor aprobó una topología distinta. Aula Virtual requiere inicio de sesión; la rúbrica vigente y cualquier comentario docente siguen sin verificarse.

### Revisión de la lista de la guía

| Verificación | Estado | Evidencia disponible | Brecha |
|---|---|---|---|
| SSH real de administración en TCP 2200 y TCP 22 externo dirigido a Cowrie | Cumple en la simulación | WAN TCP 22 se redirigió a Cowrie TCP 2222; un cliente LAN autenticó por clave y host key a OpenSSH en `10.10.20.10:2200`. WAN no alcanzó TCP 2200. | El servidor OpenSSH y Cowrie comparten kernel y sistema de archivos de una VM Kali; no es una VM Ubuntu separada. |
| Cowrie ejecutado sin privilegios | Cumple | El script inicia Cowrie con `runuser -u kali`. | La corrida usa el usuario `kali` dentro de Kali; no una VM Ubuntu separada. |
| Bloqueo DMZ→LAN y capturas de reglas | Cumple en la simulación | Las pruebas bloquearon TCP 22/443 y el volcado posterior de nftables conserva reglas y contadores en `docs/evidencia/nftables-ruleset-after-tests-2026-12-08.txt`. | El firewall es nftables dentro de una VM; no se instaló pfSense ni se probaron VMs independientes. |
| Envío centralizado de bitácoras | Cumple | 25 eventos filtrados de Cowrie y rsyslog coinciden byte por byte. | Colector y servicios LAN son alias dentro del mismo namespace. |
| Alertas de Suricata durante la prueba | Cumple | 61 coincidencias con reglas locales, asociadas al origen WAN del laboratorio. | Una conexión puede activar varias reglas; el conteo no representa ataques distintos ni mide la eficacia general. |
| Script de prueba y video de QA6 | Cumple | `scripts/lab-kali-run-all.sh` y `video/QA6_terminal_real.mp4` están disponibles. | La grabación consulta las salidas guardadas; no vuelve a ejecutar las pruebas de red. |
| Entrega sin llaves privadas | Cumple | El ZIP final revisado no contiene llaves privadas ni registros crudos. | Las llaves se generan solo durante la ejecución local del laboratorio. |

Las siete verificaciones de la lista final tienen evidencia dentro de la simulación local; esto no acredita la arquitectura recomendada de cinco VMs. La guía recomienda Kali en WAN; pfSense/OPNsense con NAT, ACL, Suricata y OpenVPN; Ubuntu con Cowrie en DMZ; Ubuntu con HTTPS/SFTP y CA en LAN; y Ubuntu con rsyslog en LAN. La corrida usa una sola VM Kali con cuatro namespaces. No se probó la topología de cinco VMs ni se confirmó que el profesor la haya aprobado.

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
    L -->|SSH admin TCP 2200| D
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

En la corrida del 8 de diciembre, `sshd` permitió el reenvío local solo con clave y limitó `PermitOpen` a `10.10.30.30:443`. El cliente verificó la clave pública del servidor antes de abrir el túnel. El resultado quedó registrado en `ssh-tunnel-result.txt`.

## Resultados y evidencia

| Prueba observada el 8 dic. | Resultado | Alcance |
|---|---|---|
| Nmap desde WAN | TCP 22 respondió en `192.168.10.2`; DNAT a Cowrie `10.10.20.10:2222` | Un host y un puerto del lab |
| Hydra | Dos credenciales ficticias; una combinación válida | No se usaron cuentas reales |
| Sesión Cowrie | Registró la sesión emulada y sus comandos | La consola no ejecutó comandos en el host |
| Suricata | 61 alertas de firmas locales | No equivale a 61 ataques únicos ni a cobertura general |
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

- **La topología de referencia requiere confirmación docente.** La guía sugiere cinco VMs y pfSense/OPNsense, pero no hay respuesta del profesor que confirme que ese fue el diseño aprobado.
- **Una sola VM y un kernel compartido.** Si la rúbrica espera varios equipos independientes, ejecutar una versión con VMs separadas y conservar evidencia de cada segmento.
- **Sin pfSense.** La implementación observada usa nftables. No decir que pfSense quedó configurado.
- **LAN colapsada.** Colector y servicios comparten namespace. Separarlos en hosts distintos para fortalecer la prueba de flujo y retorno.
- **Sin correlación completa de firewall e IDS.** Cowrie y rsyslog coinciden byte por byte, y Suricata observó el mismo origen WAN; falta asociar contadores de nftables y alertas por flujo/tiempo.
- **El demo web no inicia la VM.** Abre en un clic desde GitHub Pages y muestra diagramas, resultados y video. El laboratorio vivo requiere un equipo con VMware y Kali preparada.
- **Reglas IDS de laboratorio.** Describirlas como firmas locales simples y evitar conclusiones sobre tasa de detección o eficacia general.

## Evaluación y pasos para cerrar brechas

No asigno una nota numérica: el desglose de 25 puntos que aparecía en borradores anteriores no se pudo contrastar con la rúbrica vigente de Aula Virtual. La lista final de la guía ya tiene evidencia en sus siete puntos dentro de la simulación, pero la arquitectura de cinco VMs sugerida aún no está montada. El resultado no permite asegurar una calificación de 10.

La brecha de mayor impacto sigue siendo la topología: la guía recomienda cinco VMs con OpenVPN y Suricata en pfSense/OPNsense, mientras la corrida probada usa una VM con namespaces y un firewall nftables. El SSH admin en TCP 2200 y la captura de reglas nftables ya se verificaron en ese entorno. Para demostrar aislamiento entre hosts faltan las cuatro VMs adicionales, configurar redes independientes y repetir la matriz; la demo web no inicia VMs remotas.

## Bitácora

- **1 dic. 2026:** scripts de segmentación, Cowrie, Suricata, rsyslog y pruebas integradas preparados.
- **2 dic. 2026:** video de respaldo de la VM Kali aislada.
- **7 dic. 2026:** se prepararon el video de 7:38 y un deck de apoyo a partir de esa evidencia.
- **8 dic. 2026:** la corrida QA6 pasó las pruebas WAN, SSH admin TCP 2200, VPN, túnel SSH, HTTPS, SFTP, Cowrie, Suricata y rsyslog; guardó el volcado nftables y confirmó la restauración de los archivos de configuración de Cowrie. Después se grabaron directamente desde VMware 88 cuadros de la consola; el guion del video solo lee archivos de esa corrida.

## Guion de demostración

1. Mostrar la topología ejecutada y decir que son cuatro namespaces dentro de una VM.
2. Escanear únicamente `192.168.10.2:22` desde el cliente aislado y mostrar el DNAT a Cowrie.
3. Mostrar en Cowrie la sesión ficticia y señalar que la terminal es una emulación.
4. Consultar la alerta Suricata local y el evento Cowrie recibido por rsyslog.
5. Mostrar el bloqueo WAN sin VPN y luego HTTPS/SFTP por OpenVPN.
6. Mostrar el túnel SSH por OpenVPN, la host key verificada, el reenvío limitado a HTTPS y el SFTP con SHA-256 coincidente.
7. Cerrar aclarando que se ejecutó una VM con cuatro namespaces y confirmar con el profesor si esperaba VMs independientes.

## Conclusión

La corrida demuestra controles defensivos dentro de una simulación aislada de una VM. Los siete puntos de la lista final de la guía cuentan con evidencia dentro de esa simulación, incluido el SSH real de administración en TCP 2200 y el snapshot de reglas nftables. Esto no demuestra la arquitectura de cinco VMs ni una instalación de pfSense. No se asigna una calificación numérica porque la rúbrica vigente de Aula Virtual y la aprobación docente de la topología no se pudieron verificar.

## Bibliografía

1. Universidad Autónoma de Aguascalientes. *Recurso de la asignatura Seguridad e Integridad de Sistemas.* Aula Virtual (requiere inicio de sesión; consigna y rúbrica vigentes no verificadas): https://aulavirtual.uaa.mx/mod/resource/view.php?id=425767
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
- `scripts/lab-kali-integration-tests.sh`: pruebas de integración, incluidos SSH admin TCP 2200 y su bloqueo desde WAN.
- `docs/EVIDENCIA_CORRIDA_2026-12-08.md`: resultados agregados y filtrados de la corrida completa.
- `demo/index.html`: portal local de demo que abre con `ABRIR-DEMO.bat` o `abrir-demo.sh`.
- `scripts/capturar-terminal-qa6.ps1`: captura con `vmrun captureScreen` la consola virtual de la VM mientras un guion de solo lectura consulta las salidas guardadas.
- `video/QA6_terminal_real.mp4` y `video/QA6_terminal_real.vtt`: grabación de la consola QA6 con voz en español y subtítulos.
- `video/Demo_Proyecto_Final-respaldo-2026-12-02.mp4`: video anterior; no contiene la prueba posterior de SSH admin.

Las llaves privadas y los registros crudos se mantienen fuera de Git. Las salidas nuevas se deben revisar y filtrar antes de compartirlas.
