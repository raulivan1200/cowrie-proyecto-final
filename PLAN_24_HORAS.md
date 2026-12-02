# Plan de trabajo · Laboratorio Cowrie en 24 horas

## Objetivo

Montar en VMware un laboratorio privado que muestre los controles de seguridad descritos en la guía del curso. Ejecutar un pentest **únicamente contra los equipos propios del laboratorio**, observar qué registra cada defensa y grabar una sola demostración con OBS y narración TTS en español.

La entrega audiovisual es `Demo_Proyecto_Final.mp4`, de 6 a 8 minutos, y el texto exacto de la locución es `Guion_Demo.txt`. El video debe documentar pruebas observadas y su resultado real. El listado oficial de criterios de calificación no está adjunto, por lo que la guía base orienta este plan, pero no permite prometer una calificación concreta.

## Arquitectura de la demostración

La siguiente tabla conserva las direcciones de ejemplo de la guía. Confirma que no choquen con la red anfitriona antes de usarlas. Mantén **todos los segmentos de prueba virtuales y desconectados de interfaces puenteadas**.

| VM | Segmento | Dirección de ejemplo | Función |
|---|---|---|---|
| Kali | WAN de laboratorio | `192.168.10.50` | Escaneo y prueba SSH limitados al pfSense del laboratorio. |
| pfSense | WAN / DMZ / LAN | `192.168.10.2` / `10.10.20.1` / `10.10.30.1` | NAT, filtrado entre redes, VPN y Suricata. |
| Ubuntu Cowrie | DMZ | `10.10.20.10` | Señuelo SSH; puerto administrativo `2200`, puerto Cowrie `2222`. |
| Ubuntu logs | LAN | `10.10.30.20` | Receptor rsyslog en TCP `514`. |
| Ubuntu servicios | LAN | `10.10.30.30` | HTTPS con CA propia y acceso SFTP de prueba. |

**Flujo principal:** Kali `192.168.10.50` → WAN de pfSense `192.168.10.2:22` → NAT → Cowrie `10.10.20.10:2222`. Cowrie envía sus eventos JSON al colector `10.10.30.20:514/TCP`. No conectes la máquina señuelo al router doméstico ni a Internet.

```mermaid
flowchart LR
    Kali["Kali<br/>192.168.10.50"] -->|"SSH de prueba :22"| FW["pfSense<br/>WAN .10.2"]
    FW -->|"NAT TCP 22 a 2222"| Honeypot["Cowrie<br/>DMZ 10.10.20.10"]
    Honeypot -->|"TCP 514 permitido"| Logs["rsyslog<br/>LAN 10.10.30.20"]
    FW -->|"OpenVPN: 443 y SFTP 22"| Services["HTTPS y SFTP<br/>LAN 10.10.30.30"]
    Honeypot -. "DMZ a LAN bloqueado" .-> Services
    FW -. "Suricata IDS" .-> Kali
```

Usa una cuenta y contraseñas inventadas solo para la sesión grabada. No reutilices contraseñas reales. Sirve de guía el ejemplo del PDF, pero confirma formato y comportamiento con la versión instalada de Cowrie.

## Preflight y equipo

Observaciones del equipo al preparar este plan: VMware Workstation `17.5.2`, OBS `32.2.2`, TTS de Windows con voz **Microsoft Sabina Desktop (`es-MX`)**, ninguna VM de VMware encendida y aproximadamente **3.4 GiB de RAM libre** en esa revisión. Los valores de uso cambian.

1. Comprueba de nuevo RAM, espacio, VMs, ISOs, interfaces virtuales y versiones.
2. Si la memoria libre baja de `2 GiB`, no inicies otra VM. Mantén al menos `2 GiB` disponibles para Windows y OBS durante la prueba. Arranca las VMs por fases y anota cuántas lograron permanecer activas a la vez.
3. Guarda VMs y material de grabación en una carpeta local fuera del historial Git. No copies imágenes grandes, secretos ni resultados de ataque a este repositorio.
4. Prepara OBS a 1920 × 1080 y 30 fps. Graba el archivo fuente en MKV. Después de revisarlo, remuxea a MP4. Graba la voz Sabina como pista o introdúcela como fuente de audio de OBS. Comprueba el medidor de audio antes de grabar la toma definitiva.

## Calendario de 24 horas

| Ventana | Trabajo y decisión de salida |
|---|---|
| **H00–H02 · Inventario** | Leer la guía, inventariar las VMs e ISOs existentes, anotar versiones, confirmar almacenamiento/RAM, crear la bitácora y dibujar la topología. **Salida:** ningún componente se da por instalado sin evidencia del inventario. |
| **H02–H05 · Segmentación** | Crear redes virtuales aisladas para WAN de laboratorio, DMZ y LAN. Instalar o seleccionar pfSense y asignarle tres interfaces. Conectar Kali solo a la WAN de laboratorio. Crear las tres VMs Ubuntu para Cowrie, colector de logs y servicios. Confirmar el aislamiento antes de instalar. **Salida:** cada VM está en la interfaz que indica la tabla y las redes no usan `Bridged`. |
| **H05–H08 · pfSense y NAT** | Asignar y probar las IPs de cada segmento. Si la opción de bloqueo RFC1918 de pfSense impide el tráfico de Kali, deshabilítala **solo en la interfaz WAN aislada de este laboratorio** y deja anotado por qué. Crea el NAT TCP WAN `22` → `10.10.20.10:2222` y su regla asociada. No crees redirecciones en el router físico. **Salida:** conexión SSH a la IP de pfSense alcanza el puerto de Cowrie. |
| **H08–H11 · Cowrie** | Configurar SSH real de administración en `2200`; validar el acceso administrativo desde la red apropiada antes de cerrar la sesión de consola. Instalar y correr Cowrie con usuario sin privilegios, escuchar en `2222`, habilitar JSON y configurar credenciales exclusivamente ficticias. Registrar versión y estado. **Salida:** `cowrie status` indica que escucha y una conexión local de Kali queda registrada en Cowrie. |
| **H11–H14 · Aislamiento y logs** | En DMZ, permitir primero Cowrie → `10.10.30.20:514/TCP`. Después bloquear DMZ → LAN y dejar salida mínima necesaria para el laboratorio. Configurar rsyslog para seguir `cowrie.json` y enviarlo al colector, que guardará los mensajes recibidos en su archivo de honeypot. Reiniciar servicios y verificar emisor y receptor. **Salida:** un evento identificable llega al log central; los demás accesos DMZ → LAN a un puerto de prueba fallan. |
| **H14–H16 · Suricata** | Activar Suricata en modo IDS en pfSense en la interfaz donde pfSense observe la prueba. Actualizar/habilitar reglas disponibles en el equipo. Hacer una sola conexión SSH y un escaneo de puertos limitado contra `192.168.10.2`; observar `Alerts`/EVE y guardar el resultado. Suricata en la red ve metadatos de red y patrones de conexiones. **Cowrie** es quien registra la autenticación y los comandos dentro del señuelo, pues el contenido SSH se cifra. No atribuyas a Suricata lectura de contraseñas o comandos cifrados. Si no aparece alerta, documenta el estado, revisa la interfaz/reglas y prueba una regla local de IDS para conexiones SSH repetidas. |
| **H16–H18 · Pentest de laboratorio** | Confirma que Kali está en el segmento WAN virtual y verifica dos veces la IP de destino. Ejecuta `nmap -sT -sV -p 1-1024 --max-retries 1 --reason 192.168.10.2`. Desde Kali crea una lista temporal pequeña de contraseñas ficticias que incluya la contraseña configurada en `userdb.txt` y ejecuta `hydra -l root -P ./contraseñas-prueba.txt -t 2 -f ssh://192.168.10.2:22`. No uses el diccionario completo de Kali ni reutilices credenciales reales. Después, `ssh root@192.168.10.2` y dentro de la terminal simulada de Cowrie ejecuta `ls`, `whoami`, `cat /etc/passwd` y `uname -a`. Comprueba que DMZ → LAN sigue bloqueado salvo el colector. **Salida:** evidencia cotejada de intentos, eventos, alertas que realmente aparecieron y acción del firewall. |
| **H18–H20 · Servicios y VPN** | Configurar una CA local y servidor HTTPS en `10.10.30.30`. Configurar SFTP con archivo ficticio de prueba y cuenta limitada. Crear OpenVPN de acceso remoto en pfSense, exportar una configuración de cliente para el laboratorio y aplicar reglas del túnel solo hacia HTTPS/SFTP de `10.10.30.30`. Valida el certificado en el cliente y compara SHA-256 del archivo antes/después. Desde WAN de prueba, sin VPN, verifica que los servicios LAN no respondan. **Salida:** los servicios funcionan por VPN y el hash transferido coincide. |
| **H20–H21 · Ensayo y guion** | Completar la matriz de pruebas. Ordenar ventanas, ocultar campos secretos y ejecutar `scripts/generar-narracion.ps1` para crear `entrega/narracion.wav` con la voz Sabina en español. Medir la duración del audio y ensayar la demostración siguiendo los tiempos del guion. **Salida:** todas las escenas se pueden volver a reproducir y la locución cabe en el video. |
| **H21–H23 · Video final** | Abrir OBS, mostrar las ventanas de Kali, pfSense, Cowrie, Suricata, colector, HTTPS/SFTP y OpenVPN. Grabar una sola toma narrativa o una única pieza final continua de 6–8 minutos. Renderizar/remuxear a MP4 y verificar el audio. **Salida:** `Demo_Proyecto_Final.mp4` abre y la secuencia de evidencias se entiende. |
| **H23–H24 · Verificación y cierre** | Reproducir entero el MP4; cotejar cada locución con el TXT y con las capturas/logs; comprobar que no aparecen contraseñas reales ni claves privadas. Anotar pruebas aprobadas, fallidas y sin alerta, versiones y estado de las VMs. Guardar todo en `entrega/`. **Salida:** estado comprobable, sin afirmaciones de pruebas que no se ejecutaron. |

## Reglas de firewall que se deben observar

1. El NAT de entrada limita WAN TCP `22` al destino Cowrie `10.10.20.10:2222`.
2. La primera excepción DMZ permite el origen `10.10.20.10` y destino `10.10.30.20` en TCP `514`.
3. Una regla posterior bloquea DMZ net → LAN net. Incluye otra prueba de servicio para evitar declarar éxito por un simple ping fallido.
4. Cualquier regla temporal se documenta y se retira al terminar. Las reglas de WAN no se aplican al router doméstico.
5. La sesión VPN solo alcanza el host de servicios en TCP `443` y el puerto SFTP decidido para el lab, normalmente TCP `22`.

## Matriz de pruebas y criterios

Completa cada casilla con `PASS`, `FAIL` o `NO OBSERVADO`, una hora y una ruta de evidencia. `PASS` requiere una captura, salida o registro original. Si una IDS no alerta, conserva la evidencia sin ocultar esa limitación.

| Prueba | Resultado que debe verificarse | Evidencia local |
|---|---|---|
| NAT | TCP `192.168.10.2:22` se redirige a Cowrie `10.10.20.10:2222`. | Captura NAT/regla y sesión entrante de Cowrie. |
| Cuenta señuelo | Cowrie acepta una credencial ficticia configurada. | Evento JSON del login. |
| Fuerza bruta limitada | Hydra prueba únicamente la IP de pfSense aislada y queda en Cowrie como intentos de login. | Línea de comando, JSON de Cowrie y bitácora con destino y duración. |
| Comandos del atacante | La sesión simula `ls`, `whoami`, `cat /etc/passwd` y `uname -a`. | Eventos de comandos Cowrie y captura de la terminal del señuelo. |
| Suricata | Se muestra si detectó escaneo o conexiones SSH repetidas en esa interfaz. | Alerta con hora, dirección, firma/SID e interfaz. |
| Envío centralizado | El evento de prueba Cowrie también llega al receptor TCP 514. | Mensaje correlacionable en Cowrie y archivo del colector. |
| Bloqueo DMZ–LAN | La DMZ no alcanza un puerto de prueba del servidor LAN. | Registro del firewall y resultado de conexión fallida. |
| Excepción de logs | Cowrie sí llega a `10.10.30.20:514/TCP`. | Registro en archivo central y regla correspondiente. |
| HTTPS/CA | El cliente muestra el certificado firmado por la CA del laboratorio y abre el servicio solo por VPN. | Captura del navegador y datos públicos del certificado. |
| SFTP | Transferencia del archivo ficticio completa con hashes SHA-256 coincidentes. | Hashes y registro de sesión. |
| OpenVPN | El cliente conecta y las reglas del túnel dejan entrar solo a los servicios del servidor LAN previstos. | Estado del túnel, reglas y pruebas desde VPN/WAN. |
| Video/TTS | MP4 completo, imagen legible, voz Sabina sincronizada y texto igual al guion. | Reproducción completa y comprobación del archivo. |

Luna puede usar [la plantilla de matriz](plantillas/matriz-pruebas.md) y copiarla al directorio local `entrega/` antes de iniciar las pruebas.

## Orden de la demo

1. **0:00–0:40** — Título, diagrama y límites de la red virtual.
2. **0:40–1:30** — pfSense y NAT de `22` a Cowrie `2222`.
3. **1:30–2:45** — Pentest controlado desde Kali y comandos simulados en la sesión Cowrie.
4. **2:45–4:00** — Mismos intentos en logs centrales y resultado real de Suricata.
5. **4:00–4:45** — Excepción rsyslog `514/TCP` y bloqueo DMZ → LAN.
6. **4:45–6:20** — OpenVPN, certificado HTTPS de la CA propia y transferencia SFTP con SHA-256.
7. **6:20–7:00** — Conclusiones, límites y pruebas no observadas.

## Estructura local de entrega

```text
entrega/
  bitacora.md
  matriz-pruebas.md
  inventario-vms.md
  Demo_Proyecto_Final.mp4
  fuente-obs.mkv
  narracion.wav
  capturas/
  logs/
```

`entrega/` y los formatos de video, audio, logs y paquetes VPN están excluidos de Git. Los logs pueden incluir credenciales de prueba y la grabación puede revelar datos del escritorio. Verifica privacidad antes de compartirlos.

## Referencias técnicas

- Cowrie, instalación: <https://docs.cowrie.org/en/latest/INSTALL.html>
- Cowrie, eventos: <https://docs.cowrie.org/en/stable/OUTPUT.html>
- pfSense, NAT: <https://docs.netgate.com/pfsense/en/latest/nat/port-forwards.html>
- pfSense, OpenVPN: <https://docs.netgate.com/pfsense/en/latest/recipes/openvpn-ra.html>
- Suricata, salida EVE: <https://docs.suricata.io/en/latest/output/eve/eve-json-output.html>
- rsyslog, reenvío TCP: <https://docs.rsyslog.com/doc/getting_started/forwarding_logs.html>
- OBS, ajustes de grabación: <https://obsproject.com/kb/standard-recording-output-guide>
