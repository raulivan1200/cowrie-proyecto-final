# Laboratorio aislado con Cowrie

Proyecto de seguridad informática para observar intentos de acceso SSH en Cowrie y comprobar el filtrado, la detección y el registro del tráfico dentro de una red privada.

## Demostración

[![Ver la demostración grabada en OBS](video/portada.png)](video/Demo_Proyecto_Final.mp4)

[Abrir o descargar el video](video/Demo_Proyecto_Final.mp4) · 7 min 38 s · MP4, H.264, 1920 × 1080 a 30 fps, audio AAC estéreo.

## Topología

El laboratorio se ejecutó en una sola máquina virtual Kali Linux, sin conexión a redes externas. Cuatro espacios de nombres de red se conectan mediante pares de interfaces `veth`.

```mermaid
flowchart LR
  subgraph Kali[Una máquina virtual Kali Linux aislada]
    WAN[cowrie-wan<br/>Cliente: 192.168.10.50]
    FW[cowrie-fw<br/>nftables · Suricata · OpenVPN]
    DMZ[cowrie-dmz<br/>Cowrie: 10.10.20.10:2222]
    LAN[cowrie-lan<br/>rsyslog · HTTPS · SFTP]
    WAN -->|SSH TCP 22| FW
    FW -->|DNAT a TCP 2222| DMZ
    DMZ -->|Eventos TCP 514| LAN
    WAN -->|Túnel OpenVPN| FW
    FW -->|HTTPS y SFTP por VPN| LAN
  end
```

Los espacios de nombres comparten el núcleo Linux y el sistema de archivos de Kali. No son máquinas virtuales independientes. El colector `10.10.30.20` y los servicios `10.10.30.30` son direcciones alias de una misma interfaz en `cowrie-lan`.

## Resultados de la corrida

| Comprobación | Resultado |
|---|---|
| Acceso al señuelo | Nmap encontró abierto `192.168.10.2:22`; nftables redirigió la conexión a Cowrie en `10.10.20.10:2222`. |
| Intentos SSH | Hydra hizo dos intentos con contraseñas ficticias y encontró una combinación válida. |
| Sesión Cowrie | El señuelo registró el acceso y los comandos. Sus respuestas fueron emuladas; no se ejecutaron en un servidor real. |
| Alertas de red | Suricata generó 61 alertas con reglas locales del laboratorio. |
| Registro central | rsyslog recibió eventos Cowrie por TCP 514. |
| Filtrado de red | nftables bloqueó DMZ→LAN por TCP 22 y 443 y permitió el envío al colector por TCP 514. |
| VPN y servicios | Sin VPN, el cliente WAN no llegó a HTTPS ni SFTP. Por OpenVPN, HTTPS validó la CA local y SFTP transfirió un archivo con el mismo SHA-256 en origen y destino. |

Las cifras describen esta corrida. Las alertas locales no evalúan la eficacia general de Suricata.

## Herramientas

| Componente | Versión o función observada |
|---|---|
| Kali Linux | 2026.3 |
| Cowrie | 3.1.10, del repositorio oficial |
| nftables | NAT y reglas de filtrado |
| Suricata | 8.0.8, con firmas locales |
| rsyslog | 8.2610.0, recepción TCP 514 |
| OpenVPN | Acceso del cliente de prueba a servicios internos |
| Nmap y Hydra | Pruebas limitadas dentro de la red aislada |

## Preparación y ejecución

Se necesita Kali Linux, el usuario sin privilegios `kali`, Git y las herramientas del laboratorio. Cowrie debe quedar instalado en `/home/kali/cowrie`. La instalación oficial de Cowrie está en la [guía del proyecto](https://docs.cowrie.org/en/stable/INSTALL.html).

Instala las dependencias del sistema antes de desconectar la red de la VM:

```bash
sudo apt update
sudo apt install -y git python3-venv python3-dev python3-paramiko \
  libssl-dev libffi-dev build-essential nftables iproute2 suricata rsyslog \
  openvpn openssh-server openssl nmap hydra curl netcat-openbsd
```

Instala la revisión de Cowrie usada en esta corrida:

```bash
sudo -u kali git clone https://github.com/cowrie/cowrie.git /home/kali/cowrie
sudo -u kali git -C /home/kali/cowrie checkout ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c
sudo -u kali bash -lc 'cd /home/kali/cowrie && python3 -m venv cowrie-env && source cowrie-env/bin/activate && python -m pip install --upgrade pip && python -m pip install -e .'
```

Clona este proyecto. Antes de iniciar el laboratorio, apaga o desconecta el adaptador externo de Kali y confirma que no tenga una ruta IPv4 predeterminada. El primer script se detiene si detecta una.

```bash
git clone https://github.com/raulivan1200/cowrie-proyecto-final.git
cd cowrie-proyecto-final
sudo bash scripts/lab-kali-netns-up.sh
sudo bash scripts/lab-kali-services-up.sh
sudo bash scripts/lab-kali-optional-services-up.sh
sudo bash scripts/lab-kali-integration-tests.sh
```

Los scripts crean los espacios de nombres, configuran nftables y levantan los servicios y pruebas. Están preparados para una instalación nueva del laboratorio; si ya existen esos espacios de nombres, el primer script se detiene para no sobrescribirlos. Ejecuta Nmap, Hydra y SSH únicamente contra el destino privado de pruebas.

## Archivos del proyecto

- [`video/Demo_Proyecto_Final.mp4`](video/Demo_Proyecto_Final.mp4): demostración grabada con OBS.
- `scripts/`: configuración y pruebas del laboratorio Kali.
- [`GUION_DEMO.txt`](GUION_DEMO.txt): texto de la narración.
- [`scripts/generar-narracion.ps1`](scripts/generar-narracion.ps1): genera el audio por escenas y sincroniza la presentación local.
- [`referencias/Guia_Honeypot_Cowrie.pdf`](referencias/Guia_Honeypot_Cowrie.pdf): guía de referencia del proyecto.

## Alcance

La guía de referencia propone pfSense y varias máquinas virtuales. Esta corrida usó nftables y cuatro espacios de nombres dentro de una VM Kali. Cowrie emuló los comandos SSH. La demostración no incluye una instalación de pfSense ni mide la eficacia general de las reglas de Suricata.

El MP4 enlazado arriba es la demostración pública. Las máquinas virtuales, llaves, credenciales y registros sin filtrar se conservan fuera del repositorio.
