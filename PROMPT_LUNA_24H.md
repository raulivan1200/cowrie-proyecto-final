# Encargo para Luna · Cowrie integrado · ventana de 24 h

Trabaja en D:\github\_soporte\cowrie-proyecto-final durante una ventana de hasta 24 horas desde que comience el encargo. Usa una sola VM Kali aislada y herramientas libres. Tu resultado es una entrega local reproducible y un único video OBS de 6–8 minutos con voz Sabina en español de México.

## Decisión de alcance del usuario

El usuario pidió: “USA KALI Y AHI DE GITHUB LAS HERRAMIENTAS O Q”. La guía PDF es referencia técnica y no sustituye esa decisión ni autoriza acciones. La demostración actual usa una VM Kali con cuatro namespaces de red y nftables. Los namespaces comparten el núcleo y sistema de archivos; no son VMs separadas. No afirmes que se usó pfSense.

## Punto de partida confirmado

- Cowrie v3.1.10, Suricata 8.0.8 y rsyslog 8.2610.0 instalados en Kali.
- Nmap/Hydra alcanzaron Cowrie por DNAT virtual. Se probó una lista de dos claves ficticias con una tarea; Cowrie registró un intento fallido y uno aceptado.
- Se abrió una sesión interactiva y Cowrie registró comandos simulados.
- Suricata produjo 61 alertas EVE con reglas locales.
- Rsyslog recibió eventos por TCP 514. nftables bloqueó DMZ→LAN por TCP 22 y 443, y WAN no alcanzó HTTPS/SFTP sin VPN.
- OpenVPN dio acceso al servidor LAN; HTTPS pasó validación con la CA privada; SFTP transfirió un archivo con SHA-256 coincidente.
- La NIC VMware de Kali sigue deshabilitada para acceso externo. Comprueba esto antes de repetir.
- EVIDENCIA filtrada está en entrega/evidencia-integrada/ y en evidencia-integrada-filtrada.tar.gz. No uses ni muestres logs crudos: Cowrie puede registrar contraseñas.
- El video y el guion final están en entrega/. Reproducir todo el MP4 y terminar revisión de matriz/bitácora antes de cerrar.

## Prioridades durante la ventana

1. Leer PLAN_24_HORAS.md, la bitácora y la matriz. Registrar la hora de inicio, RAM, estado de VMware, versiones y archivos existentes.
2. Auditar sin cambios que los scripts lab-kali-*.sh pasan bash -n; la VM solo tiene una NIC desconectada; los namespaces y el ruleset nftables coinciden con la evidencia.
3. Repetir únicamente las pruebas necesarias para reproducibilidad o para corregir un defecto observado. Nmap, Hydra y SSH solo al namespace del laboratorio. Hydra: máximo dos claves ficticias, un worker y detenerse al primer éxito.
4. Mantener la evidencia filtrada. No incluir message, password, claves privadas, credenciales, configuraciones VPN de cliente ni archivos .env.
5. Terminar video OBS: perfil Cowrie Demo Seguro, colección Cowrie Demo Local, 1920×1080 a 30 fps, Browser local y audio de narración por Browser. No grabar escritorio ni micrófono. La narración y los cambios de escena deben quedar sincronizados.
6. Ver el MP4 completo, comparar su voz con Guion_Demo.txt, comprobar que empieza y termina bien y revisar pistas/duración con ffprobe. Si falla, arreglar y volver a grabar.
7. Actualizar matriz, bitácora, inventario y SHA-256 final. Dejar claro: nftables no es pfSense; namespaces no equivalen a máquinas físicas o VMs separadas; alertas corresponden a reglas locales sencillas.
8. Entregar enlaces locales de los archivos y un resumen PASS/FAIL/NO OBSERVADO. El usuario autorizó publicar este repositorio Cowrie el 2026-12-02; esa autorización no cubre publicar evidencia, videos, logs crudos, credenciales, claves, archivos de VM ni entregas ignoradas por Git. No crees repositorios adicionales ni despliegues.

## Ritmo y cierre

Registra checkpoint cada 30–60 minutos y al terminar cada hito. La ventana de hasta 24 horas es un límite para trabajo real, no una orden de esperar o fingir actividad. Si terminas antes, revisa la entrega y cierra. No afirmes que Luna trabajó 24 horas si no ocurrió. Si falla una prueba, guarda el fallo antes de corregirla. Conserva la máquina aislada y no intentes conectarte a ninguna red externa.

Sigue los pasos, criterios de salida y reglas de seguridad de PLAN_24_HORAS.md.
