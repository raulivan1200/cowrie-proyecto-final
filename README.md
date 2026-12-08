# Laboratorio aislado con Cowrie

Proyecto defensivo para observar intentos SSH con Cowrie y comprobar filtrado, VPN, certificados y registro dentro de una red de pruebas sin salida externa.

## Abrir la demo

- **Desde cualquier equipo:** [abrir la demo web](https://raulivan1200.github.io/cowrie-proyecto-final/).
- **Windows:** doble clic en [`ABRIR-DEMO.bat`](ABRIR-DEMO.bat).
- **Linux o macOS:** ejecuta `bash abrir-demo.sh`.
- También puedes abrir [`demo/index.html`](demo/index.html) en un navegador.

La demo local incluye la topología real de la corrida y reproduce el video de respaldo. No inicia una VM desde cero.

## Iniciar el laboratorio en Kali

Se requiere una VM Kali preparada con Cowrie instalado en `/home/kali/cowrie` y las dependencias listadas abajo. Desactiva el adaptador de red externo de Kali antes de iniciar. En la terminal de Kali ejecuta:

```bash
sudo bash scripts/lab-kali-run-all.sh
```

El comando crea los namespaces privados, levanta Cowrie, nftables, Suricata, rsyslog, OpenVPN, HTTPS y SFTP, y ejecuta la matriz de pruebas. Se detiene si Kali tiene ruta IPv4 por defecto o si ya existen los namespaces del laboratorio. No borra ni reemplaza una corrida existente.

La demo de un clic abre el portal con navegador en cualquier equipo que ya haya descargado el repositorio. La corrida activa requiere Kali, virtualización, Cowrie y las herramientas instaladas; no se debe presentar como un instalador de VMs independientes.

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

El colector `10.10.30.20` y los servicios `10.10.30.30` son direcciones alias de una misma interfaz en `cowrie-lan`. La guía del proyecto propone pfSense y varias VMs; **esta corrida no instaló pfSense ni usó varias VMs**. No hay constancia verificada de qué diseño aprobó el profesor.

## Evidencia disponible

| Control | Resultado observado en la corrida original |
|---|---|
| Cowrie | Registro de sesión SSH y comandos con respuestas emuladas |
| Nmap y Hydra | Puerto de Cowrie accesible; dos contraseñas ficticias, una combinación válida |
| nftables | DNAT al señuelo; DMZ→LAN TCP 22/443 bloqueado y envío de logs TCP 514 permitido |
| Suricata | 61 alertas con firmas locales del laboratorio |
| rsyslog | Eventos Cowrie recibidos por TCP 514 |
| OpenVPN y HTTPS | Acceso a servicio interno por VPN y certificado validado con CA local |
| SFTP | Archivo de prueba recuperado con SHA-256 idéntico |

Las 61 alertas describen esa corrida y esas reglas locales. No representan 61 ataques ni miden la eficacia general de Suricata.

El script actualizado verifica además TCP 22/443 directamente desde WAN, verifica la host key SFTP y agrega un túnel SSH por clave limitado a HTTPS. **Estos cambios esperan una nueva corrida.** Los resultados anteriores no prueban esas comprobaciones nuevas.

## Material de entrega

- [Informe técnico y estimación contra rúbrica](docs/INFORME_TECNICO_FINAL.md).
- [Presentación editable para la defensa](docs/Defensa-Cowrie.pptx).
- [Guion de defensa y preguntas](docs/GUION_DEFENSA.md).
- [Portal de demo](demo/index.html).
- [Video de respaldo](video/Demo_Proyecto_Final.mp4) · 7 min 38 s · H.264, 1920 × 1080, 30 fps.
- [Guion del video](GUION_DEMO.txt).
- [Guía de referencia Cowrie](referencias/Guia_Honeypot_Cowrie.pdf).

## Seguridad y alcance

Ejecuta Nmap y Hydra únicamente contra los destinos privados del laboratorio. No conectes Kali mediante Bridge ni a una red externa. Cowrie imita una consola; no es un servidor real. Las salidas pueden incluir credenciales falsas y por eso los registros crudos y las llaves privadas se conservan localmente, fuera de Git. Revisa y filtra cualquier evidencia nueva antes de compartirla.

## Referencias

- [Consigna y rúbrica de la asignatura](https://aulavirtual.uaa.mx/mod/resource/view.php?id=425767).
- [Instalación de Cowrie](https://docs.cowrie.org/en/stable/INSTALL.html) y [configuración](https://docs.cowrie.org/en/stable/CONFIG.html).
- [Manual de OpenVPN 2.6](https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual.html).
- [Wiki de nftables](https://wiki.nftables.org/wiki-nftables/index.php/Main_Page).
- [Guía de Suricata](https://docs.suricata.io/en/latest/).
- [Documentación de rsyslog](https://www.rsyslog.com/doc/).
- [Manual de sshd_config](https://man.openbsd.org/sshd_config).
