# Informe técnico final: laboratorio aislado con Cowrie

**Asignatura:** Seguridad e Integridad de Sistemas

**Proyecto:** Honeypot SSH con Cowrie, segmentación, VPN y monitoreo

**Fecha de revisión:** 8 de diciembre de 2026

**Alcance del informe:** evidencia disponible en la corrida local del 2 de diciembre y cambios de documentación/scripts preparados el 8 de diciembre.

## Resumen ejecutivo

El proyecto desarrolló un laboratorio defensivo para observar accesos SSH dirigidos a Cowrie y comprobar controles de red, VPN, registro y monitoreo. La única corrida con evidencia se ejecutó dentro de **una máquina virtual (VM) Kali aislada**, con cuatro espacios de nombres conectados mediante pares `veth`. Los resultados muestran el reenvío NAT a Cowrie, el bloqueo entre DMZ y LAN, el envío de eventos a rsyslog, las alertas de Suricata con reglas locales, el acceso por OpenVPN a HTTPS/SFTP y la integridad SHA-256 de un archivo transferido.

Los resultados muestran que varios controles funcionaron dentro de la simulación. **No demuestran una instalación de pfSense ni varias máquinas virtuales independientes.** Los cuatro espacios de nombres comparten kernel y sistema de archivos. El colector y los servicios LAN también usan direcciones IP secundarias dentro del mismo espacio de nombres. Las 61 alertas describen esta corrida y sus reglas locales, no 61 ataques ni la eficacia general de Suricata.

El 8 de diciembre mejoré la verificación de la clave del servidor para SFTP, añadí pruebas directas WAN→LAN para TCP 22/443 y preparé un túnel SSH autenticado por clave, limitado a HTTPS y con verificación de identidad. **Aún no ejecuté esas pruebas nuevas en la VM**, así que no las presentes como resultados confirmados hasta guardar la evidencia de otra corrida.

## Alineación con la consigna y topología

La consigna permite un entorno de seguridad simulado o real. Evalúa diseño y documentación (5 puntos), infraestructura y comunicaciones (10), monitoreo (5) y presentación y defensa (5). Los archivos revisados no incluyen una propuesta firmada, un comentario ni un acta que confirme qué topología aprobó el profesor. La guía recomienda pfSense y varias VMs, pero esa recomendación no describe la corrida que observamos.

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

### Topología propuesta para cerrar brechas

Para fortalecer el aislamiento y el criterio de infraestructura, recomiendo una siguiente corrida con cuatro VMs: Kali como cliente de pruebas, pfSense como firewall y extremo OpenVPN, Cowrie en la DMZ y un servidor interno con HTTPS, SFTP y rsyslog en la LAN. OpenVPN permitiría acceso remoto autenticado; un túnel SSH con la clave del servidor verificada protegería el acceso al servicio permitido. Esta topología es una **recomendación**; no hay evidencia de que el profesor la aprobara ni de que ya esté implementada. Antes de decir que el docente la validó, localiza la propuesta original o consigue su confirmación.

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

| Prueba observada el 2 dic. | Resultado | Alcance |
|---|---|---|
| Nmap desde WAN | TCP 22 abierto en `192.168.10.2`; NAT a Cowrie `10.10.20.10:2222` | Un host y un puerto del lab |
| Hydra | Dos contraseñas ficticias; una combinación válida | No se usaron cuentas reales |
| Sesión Cowrie | Registró `ls`, `whoami`, `cat /etc/passwd`, `uname -a` y `exit` | Las respuestas fueron emuladas |
| Suricata | 61 alertas con reglas locales | No equivale a 61 ataques únicos ni a cobertura general |
| rsyslog | Recibió eventos Cowrie por TCP 514 | Copias locales filtradas disponibles |
| ACL DMZ→LAN | TCP 22/443 bloqueados; TCP 514 permitido al colector | Reglas nftables dentro de la VM |
| OpenVPN | Cliente obtuvo `tun0` y ruta hacia LAN | Cliente y firewall son namespaces de la misma VM |
| HTTPS | Validó certificado con la CA del laboratorio | Servicio interno de prueba |
| SFTP | Archivo enviado y recuperado con SHA-256 idéntico | Clave Ed25519; host key del servidor ahora se verifica |

### Pruebas agregadas, pendientes de nueva evidencia

1. Desde WAN, comprobar por separado que TCP 22 y TCP 443 a `10.10.30.30` no abren antes de OpenVPN.
2. Confirmar que SFTP rechaza una host key desconocida y acepta la clave registrada.
3. Por OpenVPN, abrir un túnel SSH `127.0.0.1:8443 → 10.10.30.30:443` con autenticación por clave, host key verificada y destino limitado por `PermitOpen`.
4. Consultar HTTPS a través del túnel y validar el certificado con la CA privada.

El nuevo lanzador ejecuta las etapas en orden dentro de una instalación Kali preparada. Las cuatro pruebas nuevas todavía no tienen resultado porque no hemos repetido la corrida después de los cambios.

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
- **El túnel SSH nuevo no tiene evidencia posterior al cambio.** Correr el script en la Kali aislada, revisar la salida y anexar los resultados generados.
- **Sin correlación temporal completa.** Relacionar una sesión por hora/flujo entre Cowrie, Suricata, nftables y rsyslog en una tabla de eventos.
- **Reglas IDS de laboratorio.** Describirlas como firmas locales simples y evitar conclusiones sobre tasa de detección o eficacia general.

## Estimación contra la rúbrica de 25 puntos

Esta estimación valora los materiales y la evidencia disponibles; no predice la nota del docente.

| Criterio | Máximo | Estimación actual | Razón |
|---|---:|---:|---|
| Diseño y documentación | 5 | 4 | Informe, topología, bitácora, fortalezas/debilidades y bibliografía preparados; falta constancia de aprobación y anexar corrida nueva |
| Infraestructura y comunicaciones | 10 | 7 | VPN, ACL, certificados, HTTPS y SFTP tienen evidencia previa; una sola VM, sin pfSense ni SSH tunnel validado en corrida |
| Control y monitoreo | 5 | 4 | Cowrie, Suricata y rsyslog aparecen en evidencia; falta correlación completa y varias máquinas independientes |
| Presentación y defensa | 5 | 4 | Video y deck de apoyo; la defensa en vivo y preguntas no se pueden calificar antes de presentarse |
| **Total estimado** | **25** | **19/25** | **7.6/10 equivalente, no calificación oficial** |

Para acercarse a 25, confirma cuál topología pidió el profesor y ejecuta esa configuración; si acepta la recomendación, monta las cuatro VMs descritas arriba. Después guarda evidencia del túnel SSH, relaciona los registros de un mismo evento y practica una defensa que separe los resultados actuales de las pruebas pendientes. Si no alcanzas a montar varias VMs, explica el alcance real y evita llamarlo un laboratorio multi-VM.

## Bitácora

- **1 dic. 2026:** scripts de segmentación, Cowrie, Suricata, rsyslog y pruebas integradas preparados.
- **2 dic. 2026:** corrida de la VM Kali aislada; se conservaron pruebas y evidencia filtrada fuera del repositorio.
- **7 dic. 2026:** se prepararon el video de 7:38 y un deck de apoyo a partir de esa evidencia.
- **8 dic. 2026:** se creó un deck editable para la defensa, se documentaron los límites, se reforzó la verificación de host key, se añadieron pruebas para WAN y un túnel SSH restringido, y se preparó un comando único de arranque. Los cambios nuevos esperan una corrida controlada.

## Guion de demostración

1. Mostrar la topología ejecutada y decir que son cuatro namespaces dentro de una VM.
2. Escanear únicamente `192.168.10.2:22` desde el cliente aislado y mostrar el DNAT a Cowrie.
3. Mostrar en Cowrie la sesión ficticia y señalar que la terminal es una emulación.
4. Consultar la alerta Suricata local y el evento Cowrie recibido por rsyslog.
5. Mostrar el bloqueo WAN sin VPN y luego HTTPS/SFTP por OpenVPN.
6. Si la nueva corrida pasa, abrir el túnel SSH y verificar su host key, el destino permitido y el certificado HTTPS.
7. Cerrar con límites, acciones pendientes y el video de respaldo.

## Conclusión

La corrida demuestra controles defensivos dentro de una simulación aislada. En la entrega, separa los resultados que ya tienen evidencia de las pruebas que agregamos al código pero aún no ejecutamos. Puedes sumar puntos al mostrar la matriz actualizada y confirmar que el profesor acepta la topología simulada. Ningún cambio garantiza un 10 antes de esa revisión.

## Bibliografía

1. Universidad Autónoma de Aguascalientes. *Seguridad e Integridad de Sistemas, ICI, 9.º semestre. Consigna del proyecto final y rúbrica.* Aula Virtual: https://aulavirtual.uaa.mx/mod/resource/view.php?id=425767
2. Cowrie Project. *Cowrie Documentation: Installation.* https://docs.cowrie.org/en/stable/INSTALL.html
3. Cowrie Project. *Cowrie Documentation: Configuration.* https://docs.cowrie.org/en/stable/CONFIG.html
4. OpenVPN Inc. *OpenVPN 2.6 Manual.* https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual.html
5. Netfilter Project. *nftables wiki.* https://wiki.nftables.org/wiki-nftables/index.php/Main_Page
6. OISF. *Suricata User Guide.* https://docs.suricata.io/en/latest/
7. rsyslog. *Documentation.* https://www.rsyslog.com/doc/
8. OpenBSD. *OpenSSH sshd_config manual.* https://man.openbsd.org/sshd_config

## Archivos relacionados

- `README.md`: instrucciones y topología reproducible.
- `scripts/lab-kali-run-all.sh`: arranque ordenado de la corrida en Kali.
- `scripts/lab-kali-integration-tests.sh`: pruebas de integración, incluida la prueba de túnel SSH añadida el 8 de diciembre.
- `demo/index.html`: portal local de demo que abre con `ABRIR-DEMO.bat` o `abrir-demo.sh`.
- `video/Demo_Proyecto_Final.mp4`: video de respaldo de la corrida documentada.

Las llaves privadas y los registros crudos se mantienen fuera de Git. Las salidas nuevas se deben revisar y filtrar antes de compartirlas.
