# Laboratorio de red con Cowrie

Proyecto de ciberseguridad que integra un señuelo SSH, filtrado de tráfico y registro centralizado en una red de pruebas aislada. El laboratorio se ejecutó en una sola máquina virtual Kali Linux mediante espacios de nombres de red.

## Diseño

```mermaid
flowchart LR
  subgraph Kali[Una máquina virtual Kali aislada]
    WAN[cowrie-wan<br/>Cliente de pruebas]
    FW[cowrie-fw<br/>nftables · Suricata · OpenVPN]
    DMZ[cowrie-dmz<br/>Cowrie]
    LAN[cowrie-lan<br/>rsyslog · HTTPS · SFTP]
    WAN -->|SSH TCP 22| FW
    FW -->|DNAT TCP 2222| DMZ
    DMZ -->|Eventos TCP 514| LAN
    WAN -->|Túnel VPN| FW
    FW -->|TCP 22 y 443 permitidos por VPN| LAN
  end
```

Los cuatro espacios de nombres están conectados con interfaces virtuales `veth`. Comparten el núcleo y el sistema de archivos de Kali; no son máquinas virtuales independientes. La dirección `10.10.30.20` del colector y `10.10.30.30` de los servicios son alias de una misma interfaz en `cowrie-lan`.

## Resultados observados

| Prueba | Resultado de la corrida |
|---|---|
| Acceso SSH al señuelo | Nmap encontró abierto `192.168.10.2:22`; nftables redirigió la conexión a Cowrie en `10.10.20.10:2222`. |
| Intentos de acceso | Hydra probó dos contraseñas ficticias, con una tarea concurrente, y encontró una combinación válida. |
| Registro de sesión | Cowrie guardó el acceso y los comandos introducidos. Las respuestas fueron emuladas por el señuelo. |
| Detección de red | Suricata generó 61 alertas con reglas locales del laboratorio. |
| Registro central | rsyslog recibió eventos de Cowrie por TCP 514. |
| Separación de segmentos | nftables bloqueó conexiones de la DMZ a la LAN por TCP 22 y 443; permitió el envío al colector por TCP 514. |
| Acceso a servicios | Sin VPN, el cliente WAN no alcanzó HTTPS ni SFTP. Por OpenVPN, HTTPS validó el certificado de la CA local y SFTP transfirió un archivo cuyo SHA-256 coincidió en origen y destino. |

Las cifras corresponden a una corrida. Las alertas locales no miden la eficacia general de Suricata.

## Componentes

- Kali Linux 2026.3 y Cowrie 3.1.10.
- nftables para NAT y filtrado entre segmentos.
- Suricata 8.0.8 para inspección y alertas.
- rsyslog 8.2610.0 para recibir eventos por TCP.
- OpenVPN, HTTPS con una autoridad certificadora local y SFTP para las pruebas de acceso remoto.
- Nmap y Hydra para generar tráfico de prueba dentro del laboratorio.

## Ejecución

Los scripts requieren Kali Linux, privilegios de administrador y Cowrie instalado en `/home/kali/cowrie`. Instala también las herramientas indicadas arriba. Antes de empezar, desconecta el adaptador externo de la máquina virtual: el primer script se detiene si Kali tiene una ruta IPv4 predeterminada.

Desde la carpeta del repositorio, ejecuta en orden:

```bash
sudo bash scripts/lab-kali-netns-up.sh
sudo bash scripts/lab-kali-services-up.sh
sudo bash scripts/lab-kali-optional-services-up.sh
sudo bash scripts/lab-kali-integration-tests.sh
```

Las pruebas de Nmap, Hydra y SSH apuntan únicamente al espacio de nombres del laboratorio. No conectes la máquina virtual a redes domésticas, escolares o públicas.

## Archivos

- `scripts/`: configuración de la red, servicios y pruebas integradas.
- `GUION_DEMO.txt`: texto de la demostración por escenas.
- `scripts/generar-narracion.ps1`: generador local de voz y sincronización de escenas.
- `referencias/Guia_Honeypot_Cowrie.pdf`: guía de referencia del proyecto.

## Alcance

La guía de referencia plantea una arquitectura con pfSense y varias máquinas virtuales. La corrida documentada usó nftables y espacios de nombres dentro de una VM Kali. Cowrie emuló los comandos de la sesión; estos no se ejecutaron en un servidor real.
