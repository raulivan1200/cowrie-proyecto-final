# Laboratorio aislado con Cowrie

Proyecto defensivo para observar intentos SSH con Cowrie y comprobar filtrado, VPN, certificados y registro dentro de una red de pruebas sin salida externa.

## Abrir la demo con un clic

- **Desde cualquier navegador:** [abrir la demo web](https://raulivan1200.github.io/cowrie-proyecto-final/). Incluye topología, resultados, informe, presentación y video.
- **Descargar todo el material:** [paquete de entrega ZIP · 14 MB](https://raulivan1200.github.io/cowrie-proyecto-final/demo/downloads/Paquete_Cowrie_Entrega_2026-12-08-v5.zip). Incluye scripts, evidencia filtrada, guía, informe, presentación y video; no incluye discos de máquinas virtuales.
- **Windows:** doble clic en [`ABRIR-DEMO.bat`](ABRIR-DEMO.bat).
- **Linux o macOS:** ejecuta `bash abrir-demo.sh`.
- También puedes abrir [`demo/index.html`](demo/index.html) en un navegador.

La página abre el recorrido completo del proyecto desde cualquier navegador. **No arranca una máquina virtual remota**: para ejecutar la red en vivo necesitas una VM Kali preparada con VMware y correr el comando de abajo.

## Iniciar el laboratorio en Kali

Se requiere una VM Kali preparada con Cowrie instalado en `/home/kali/cowrie` y las dependencias listadas abajo. Desactiva el adaptador de red externo de Kali antes de iniciar. En la terminal de Kali ejecuta:

```bash
sudo bash scripts/lab-kali-run-all.sh
```

El comando crea los namespaces privados, levanta Cowrie, nftables, Suricata, rsyslog, OpenVPN, HTTPS y SFTP, y ejecuta la matriz de pruebas. Se detiene si Kali tiene ruta IPv4 por defecto o si ya existen los namespaces del laboratorio. No borra ni reemplaza una corrida existente.

La corrida validada el 8 de diciembre usa una sola VM con cuatro namespaces; los eventos y las pruebas pasan por una red interna sin salida externa. No la presentes como un instalador de VMs independientes, ni como una instalación de pfSense.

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

La corrida documentada usa **una VM Kali Linux aislada** y cuatro namespaces de red. Comparten kernel y sistema de archivos. Son segmentos simulados, no VMs independientes.

```mermaid
flowchart LR
  subgraph Kali[Una VM Kali Linux aislada]
    WAN[WAN · cliente\n192.168.10.50]
    FW[Firewall nftables\nSuricata · OpenVPN\n192.168.10.2]
    DMZ[DMZ · Cowrie\n10.10.20.10:2222]
    LAN[LAN\nrsyslog · HTTPS · SFTP]
    WAN -->|SSH TCP 22| FW
    FW -->|DNAT TCP 2222| DMZ
    DMZ -->|eventos TCP 514| LAN
    WAN -.->|OpenVPN 10.8.0.0/24| FW
    FW -->|servicios internos| LAN
  end
```

El colector `10.10.30.20` y los servicios `10.10.30.30` son direcciones alias de una misma interfaz en `cowrie-lan`.

## Topología sugerida por la guía del proyecto

El plan público de ICI ubica Seguridad e Integridad de Sistemas en noveno semestre, pero no publica los resultados de aprendizaje de la asignatura. La guía específica del proyecto recomienda cinco máquinas:

| Máquina | Segmento | Función |
|---|---|---|
| Kali Linux | WAN | Cliente para las pruebas de seguridad |
| pfSense u OPNsense | WAN, DMZ y LAN | Firewall, NAT, ACL, Suricata y OpenVPN |
| Ubuntu Honeypot | DMZ | Cowrie en TCP 2222; el tráfico WAN entra por TCP 22 |
| Ubuntu Servicios | LAN | HTTPS, SFTP y CA propia |
| Ubuntu Logs | LAN | Recepción centralizada con rsyslog |

Esta topología de cinco VMs es la que conviene usar como referencia para la defensa. La corrida disponible sigue siendo una VM con namespaces; no implementa pfSense ni las cinco máquinas. Tampoco se encontró una aprobación escrita del profesor. La [revisión frente a la guía](docs/INFORME_TECNICO_FINAL.md#revisión-de-la-lista-de-la-guía) detalla los siete puntos de verificación y sus brechas.

## Resultados verificados · 8 de diciembre de 2026

| Control | Resultado |
|---|---|
| Nmap y Cowrie | TCP 22 llegó al señuelo por DNAT; Cowrie emuló la sesión |
| Hydra | Dos credenciales ficticias; una combinación válida |
| nftables | WAN sin VPN y DMZ no alcanzaron LAN en TCP 22/443; TCP 514 llegó al colector |
| Cowrie y rsyslog | 25 eventos filtrados idénticos en el origen y el colector |
| Suricata | 62 alertas de firmas locales, todas del mismo origen WAN |
| OpenVPN y túnel SSH | Ruta `tun0`; host key verificada; reenvío SSH limitado a HTTPS |
| HTTPS y SFTP | CA local validada; archivo enviado y recuperado con SHA-256 idéntico |

Los conteos describen esta corrida y las reglas locales. No representan ataques únicos ni miden la eficacia general de Suricata. La topología continúa siendo una VM con namespaces, sin pfSense ni VMs independientes. Consulta la [evidencia filtrada](docs/EVIDENCIA_CORRIDA_2026-12-08.md) y el [informe técnico](docs/INFORME_TECNICO_FINAL.md).

El script verifica TCP 22/443 desde WAN, fija la host key SSH, limita el túnel a HTTPS y valida la CA local. La corrida aislada QA del 8 de diciembre pasó esas pruebas; el video del 2 de diciembre es anterior y no muestra el túnel nuevo.

La guía también pide un SSH real de administración en TCP 2200. La corrida documentada no tiene ese servicio; la prueba de SSH real disponible es SFTP en TCP 22 dentro de la LAN virtual.

## Material de entrega

- [Informe técnico y revisión de cumplimiento](docs/INFORME_TECNICO_FINAL.md).
- [Resultados filtrados de la corrida verificada](docs/EVIDENCIA_CORRIDA_2026-12-08.md).
- [Presentación editable para la defensa](docs/Defensa-Cowrie.pptx).
- [Guion de defensa y preguntas](docs/GUION_DEFENSA.md).
- [Portal de demo](demo/index.html).
- [Video de respaldo](video/Demo_Proyecto_Final.mp4) · grabado el 2 de diciembre; no muestra el túnel SSH validado después.
- [Guion del video](GUION_DEMO.txt).
- [Guía de referencia Cowrie](referencias/Guia_Honeypot_Cowrie.pdf).
- [Plan público de ICI de la UAA](https://www.uaa.mx/portal/wp-content/uploads/2024/02/LIBRO-DE-PROFESIONES-2024-1.pdf#page=65): ubica Seguridad e Integridad de Sistemas en noveno semestre; no publica los resultados de aprendizaje de la asignatura.

## Seguridad y alcance

Ejecuta Nmap y Hydra únicamente contra los destinos privados del laboratorio. No conectes Kali mediante Bridge ni a una red externa. Cowrie imita una consola; no es un servidor real. Las salidas pueden incluir credenciales falsas y por eso los registros crudos y las llaves privadas se conservan localmente, fuera de Git. Revisa y filtra cualquier evidencia nueva antes de compartirla.

## Referencias

- [Recurso de la asignatura en Aula Virtual](https://aulavirtual.uaa.mx/mod/resource/view.php?id=425767): requiere inicio de sesión; la rúbrica vigente no se pudo verificar.
- [Instalación de Cowrie](https://docs.cowrie.org/en/stable/INSTALL.html) y [configuración](https://docs.cowrie.org/en/stable/CONFIG.html).
- [Manual de OpenVPN 2.6](https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual.html).
- [Wiki de nftables](https://wiki.nftables.org/wiki-nftables/index.php/Main_Page).
- [Guía de Suricata](https://docs.suricata.io/en/latest/).
- [Documentación de rsyslog](https://www.rsyslog.com/doc/).
- [Manual de sshd_config](https://man.openbsd.org/sshd_config).
