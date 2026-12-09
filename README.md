# Laboratorio aislado con Cowrie

Proyecto defensivo para observar intentos SSH con Cowrie y comprobar filtrado, VPN, certificados y registro dentro de una red de pruebas sin salida externa.

## Abrir la demo con un clic

- **Desde cualquier navegador:** [abrir la demo web](https://raulivan1200.github.io/cowrie-proyecto-final/demo/). Incluye topología, recorrido QA6, resultados, informe, presentación y video.
- [Presentación y guion en ZIP](https://raulivan1200.github.io/cowrie-proyecto-final/demo/downloads/Presentacion_Cowrie_actualizada.zip).
- [Paquete técnico QA6](https://raulivan1200.github.io/cowrie-proyecto-final/demo/downloads/Paquete_Cowrie_Entrega_2026-12-08-v7.zip).
- **Windows:** doble clic en [`ABRIR-DEMO.bat`](ABRIR-DEMO.bat).
- **Linux o macOS:** ejecuta `bash abrir-demo.sh`.
- También puedes abrir [`demo/index.html`](demo/index.html) en un navegador.

La página abre el recorrido completo del proyecto desde cualquier navegador. **No arranca una máquina virtual remota**: para ejecutar la red en vivo necesitas una VM Kali preparada con VMware y correr el comando de abajo.

## Iniciar el laboratorio en Kali

Se requiere una VM Kali preparada con Cowrie instalado en `/home/kali/cowrie` y las dependencias listadas abajo. Desactiva el adaptador de red externo de Kali antes de iniciar. En la terminal de Kali ejecuta:

```bash
sudo bash scripts/lab-kali-run-all.sh
```

El comando crea los namespaces privados, levanta Cowrie, nftables, Suricata, rsyslog, OpenVPN, OpenSSH admin en TCP 2200, HTTPS y SFTP, y ejecuta la matriz. La regla permite SSH admin solo desde LAN al honeypot DMZ; WAN no alcanza ese puerto. Se detiene si Kali tiene ruta IPv4 por defecto o si ya existen los namespaces del laboratorio. No borra ni reemplaza una corrida existente.

La corrida validada el 8 de diciembre se hizo en una VM Kali con cuatro espacios de red. Los eventos y las pruebas pasaron por una red interna sin salida externa. No se levantaron VMs independientes ni se instaló pfSense.

## Preparar Kali por primera vez

Instala dependencias del sistema dentro de la VM antes de desconectarla:

```bash
sudo apt update
sudo apt install -y git python3-venv python3-dev python3-paramiko \
  libssl-dev libffi-dev build-essential nftables iproute2 suricata rsyslog \
  openvpn openssh-server openssl nmap hydra curl netcat-openbsd
```

Instala la revisión de Cowrie usada en la corrida original:

```bash
sudo -u kali git clone https://github.com/cowrie/cowrie.git /home/kali/cowrie
sudo -u kali git -C /home/kali/cowrie checkout ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c
sudo -u kali bash -lc 'cd /home/kali/cowrie && python3 -m venv cowrie-env && source cowrie-env/bin/activate && python -m pip install --upgrade pip && python -m pip install -e .'
```

## Topología ejecutada

La corrida documentada se hizo en **una VM Kali Linux** con cuatro espacios de red. Esos espacios comparten el kernel y el sistema de archivos; no son cuatro VMs separadas.

```mermaid
flowchart LR
  subgraph Kali["Una VM Kali Linux aislada"]
    WAN["WAN · cliente<br/>192.168.10.50"]
    FW["Firewall nftables<br/>Suricata · OpenVPN<br/>192.168.10.2"]
    DMZ["DMZ · Cowrie 2222<br/>OpenSSH admin 2200"]
    LAN["LAN<br/>rsyslog · HTTPS · SFTP"]
    WAN -->|SSH TCP 22| FW
    FW -->|DNAT TCP 2222| DMZ
    LAN -->|admin SSH TCP 2200| DMZ
    DMZ -->|eventos TCP 514| LAN
    WAN -.->|OpenVPN 10.8.0.0/24| FW
    FW -->|servicios internos| LAN
  end
```

El colector `10.10.30.20` y los servicios `10.10.30.30` son direcciones alias de una misma interfaz en `cowrie-lan`.

## Topología objetivo para el despliegue

El plan público de ICI ubica Seguridad e Integridad de Sistemas en noveno semestre, pero no publica los resultados de aprendizaje de la asignatura. La propuesta técnica separa el laboratorio en cinco máquinas:

| Máquina | Segmento | Función |
|---|---|---|
| Kali Linux | WAN | Cliente para las pruebas de seguridad |
| pfSense u OPNsense | WAN, DMZ y LAN | Firewall, NAT, ACL, Suricata y OpenVPN |
| Ubuntu Honeypot | DMZ | Cowrie en TCP 2222; OpenSSH admin en TCP 2200; el tráfico WAN TCP 22 se redirige a Cowrie |
| Ubuntu Servicios | LAN | HTTPS, SFTP y CA propia |
| Ubuntu Logs | LAN | Recepción centralizada con rsyslog |

Esta topología de cinco VMs es una propuesta del equipo. La corrida verificada se hizo en una VM Kali con cuatro espacios de red; no se montaron pfSense ni hosts independientes. El [informe técnico](docs/INFORME_TECNICO_FINAL.md) explica el alcance y las siete verificaciones.

## Resultados verificados · 8 de diciembre de 2026

| Control | Resultado |
|---|---|
| Nmap y Cowrie | TCP 22 llegó al señuelo por DNAT; Cowrie emuló la sesión |
| Hydra | Dos credenciales ficticias; una combinación válida |
| nftables | WAN sin VPN y DMZ no alcanzaron LAN en TCP 22/443; TCP 514 llegó al colector |
| Cowrie y rsyslog | 25 eventos filtrados idénticos en el origen y el colector |
| Suricata | 61 alertas de firmas locales en la corrida QA6 |
| OpenVPN y túnel SSH | Ruta `tun0`; host key verificada; reenvío SSH limitado a HTTPS |
| HTTPS y SFTP | CA local validada; archivo enviado y recuperado con SHA-256 idéntico |
| SSH admin TCP 2200 | LAN llegó al OpenSSH real en el honeypot DMZ; WAN quedó bloqueada; clave y host key verificadas |
| Reglas de firewall | Bloqueo DMZ→LAN probado y snapshot nftables guardado |

En QA6, Suricata marcó 61 coincidencias con reglas locales; no son 61 ataques distintos. La corrida dejó evidencia para los siete puntos de la lista final. La arquitectura de cinco VMs sigue pendiente. Consulta la [evidencia integrada](docs/EVIDENCIA_CORRIDA_2026-12-08.md), el [snapshot de nftables](docs/evidencia/nftables-ruleset-after-tests-2026-12-08.txt) y el [informe técnico](docs/INFORME_TECNICO_FINAL.md).

La matriz verifica TCP 22/443 desde WAN, SSH admin TCP 2200 solo desde LAN, fija las host keys, limita el túnel SSH a HTTPS y valida la CA local. El video nuevo muestra los comandos y las salidas guardadas en QA6; el video de respaldo del 2 de diciembre no incluye la prueba de SSH admin.

## Material de entrega

- [Guía oral técnica en Word](docs/GUIA_ORAL_TECNICA_COWRIE.docx): configuración, motivos, protocolos, fundamentos y 62 preguntas con respuestas.
- [Versión web de la guía oral](docs/GUIA_ORAL_TECNICA_COWRIE.md).
- [Guía técnica de comandos en Word](docs/GUIA_TECNICA_COMANDOS_COWRIE.docx): explicación de nftables, namespaces, pruebas, servicios, certificados y opciones de los scripts.
- [Guía técnica de comandos en PDF](output/pdf/GUIA_TECNICA_COMANDOS_COWRIE.pdf).
- [Versión web de la guía técnica](docs/GUIA_TECNICA_COMANDOS_COWRIE.md).
- [Guía para preparar y presentar el proyecto](docs/GUIA_PRACTICA_COWRIE.md).
- [Informe técnico y revisión de cumplimiento](docs/INFORME_TECNICO_FINAL.md).
- [Resultados filtrados de la corrida verificada](docs/EVIDENCIA_CORRIDA_2026-12-08.md).
- [Evidencia detallada de SSH admin TCP 2200 y reglas](docs/EVIDENCIA_CORRIDA_2026-12-08.md#resultados-verificados).
- [Presentación editable](docs/Presentacion-Cowrie.pptx).
- [Guion de la presentación](docs/GUION_PRESENTACION_COWRIE.md).
- [Portal de demo](demo/index.html).
- [Video de la consola real de QA6](video/QA6_terminal_real.mp4) · [subtítulos](video/QA6_terminal_real.vtt).
- [Video de respaldo](video/Demo_Proyecto_Final-respaldo-2026-12-02.mp4) · grabado el 2 de diciembre; no muestra la prueba posterior de SSH admin.
- `scripts/capturar-terminal-qa6.ps1` usa `vmrun captureScreen` para guardar cuadros de la consola virtual de Kali. `scripts/demo-terminal-qa6.sh` ejecuta comandos de lectura sobre las salidas guardadas; no repite las pruebas de red.
- `scripts/generar-video-demo.ps1 -InputFrameDirectory <carpeta>` arma el MP4 desde esos cuadros, suma la voz local de Windows y genera subtítulos y portada. La voz elegida es `Microsoft Raul`.
- Para volver a grabar, el equipo necesita VMware Workstation, la VM encendida y FFmpeg. La contraseña se solicita en PowerShell y se pasa como texto seguro:

  ```powershell
  $guestPassword = Read-Host 'Contraseña de Kali' -AsSecureString
  .\scripts\capturar-terminal-qa6.ps1 -VmPath '<ruta a la VMX>' -GuestPassword $guestPassword
  .\scripts\generar-video-demo.ps1 -InputFrameDirectory '<carpeta de capturas que imprimió el primer comando>'
  ```

- [Guion de voz y comandos de la captura](video/guion-demo-qa6.md); [configuración editable de la narración](video/demo-qa6.json).
- [Guion del video](GUION_DEMO.txt).
- [Material de referencia Cowrie](referencias/Guia_Honeypot_Cowrie.pdf).
- [Plan público de ICI de la UAA](https://www.uaa.mx/portal/wp-content/uploads/2024/02/LIBRO-DE-PROFESIONES-2024-1.pdf#page=65): ubica Seguridad e Integridad de Sistemas en noveno semestre; no publica los resultados de aprendizaje de la asignatura.

## Seguridad y alcance

Ejecuta Nmap y Hydra únicamente contra los destinos privados del laboratorio. No conectes Kali mediante Bridge ni a una red externa. Cowrie imita una consola; no es un servidor real. Las salidas pueden incluir credenciales falsas y por eso los registros crudos y las llaves privadas se conservan localmente, fuera de Git. Revisa y filtra cualquier evidencia nueva antes de compartirla.

## Referencias

- [Recurso de la asignatura en Aula Virtual](https://aulavirtual.uaa.mx/mod/resource/view.php?id=425767): requiere inicio de sesión; la rúbrica vigente no se pudo verificar.
- [Instalación de Cowrie](https://docs.cowrie.org/en/stable/INSTALL.html) y [configuración](https://docs.cowrie.org/en/stable/CONFIG.html).
- [Manual de OpenVPN 2.6](https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual.html).
- [Wiki de nftables](https://wiki.nftables.org/wiki-nftables/index.php/Main_Page).
- [Documentación de Suricata](https://docs.suricata.io/en/latest/).
- [Documentación de rsyslog](https://www.rsyslog.com/doc/).
- [Manual de sshd_config](https://man.openbsd.org/sshd_config).
