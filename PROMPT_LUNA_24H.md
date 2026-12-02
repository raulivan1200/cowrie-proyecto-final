# Encargo para Luna · Proyecto final Cowrie

Trabaja en este proyecto durante una ventana de hasta 24 horas desde que el usuario inicie la tarea. El objetivo es dejar el laboratorio funcional, comprobarlo con pruebas reproducibles y entregar **un video final** de 6 a 8 minutos, grabado con OBS y narrado por TTS en español. Sigue el [plan](PLAN_24_HORAS.md) y lee la [guía original](referencias/Guia_Honeypot_Cowrie.pdf) antes de instalar o configurar nada.

## Entregables

1. `Demo_Proyecto_Final.mp4`, reproducido hasta el final y con audio TTS inteligible.
2. `Guion_Demo.txt`, sincronizado con las escenas mostradas.
3. Una matriz de pruebas completada, registro de hitos, inventario de VMs y capturas de evidencia, guardados localmente en `entrega/`.
4. Estado final de las VMs y lista breve de limitaciones o pruebas fallidas.

Guarda la grabación y la evidencia en `D:\github\_soporte\cowrie-proyecto-final\entrega\`. No subas los videos, las llaves, los archivos de VMs, credenciales, logs reales, capturas del escritorio ni resultados de los ataques a GitHub.

## Reglas de trabajo

- Usa una sola conversación de trabajo y conserva el progreso en `entrega/bitacora.md`. Después de cada hito, anota hora, paso, resultado observado, evidencia y siguiente paso.
- Haz primero inventario de VMs, ISOs, procesador, RAM libre, espacio disponible, VMware, OBS y voz española. No des por instaladas ni disponibles las VMs solo porque aparezcan en un plan.
- Usa **VMware Workstation** y segmentos LAN virtuales privados. No uses `Bridged`, no conectes los segmentos de pruebas a la red de la casa, escuela o empresa, no publiques puertos del router y no expongas Cowrie a Internet.
- Limita Nmap, Hydra y SSH a la dirección WAN de pfSense dentro de este laboratorio y verifica la IP destino justo antes de cada prueba. Usa una lista pequeña de contraseñas ficticias y un máximo de dos conexiones concurrentes. Nunca pruebes las credenciales contra máquinas reales.
- No guardes llaves privadas, contraseñas reales, configuraciones VPN exportadas, certificados de cliente, archivos `.env` ni tokens en Git. No los muestres en la grabación.
- Cowrie es el señuelo. Sus comandos y respuestas son simulados. No los presentes como ejecución en el Ubuntu real.
- Comprueba el uso de RAM antes de encender cada VM. Si la RAM libre cae por debajo de 2 GiB, deja de iniciar VMs y pausa la carga hasta recuperar margen. No termines procesos del usuario para obtener recursos.
- Si falla una prueba, registra el fallo antes de reparar, explica la causa verificada, repítela y deja constancia del resultado. No marques como alerta observada lo que solo está planeado.
- Antes de cerrar, revisa el video entero, el texto del guion, las horas de los registros y cada resultado que afirmes. Nunca declares aprobadas pruebas sin evidencia.

## Hitos y prioridad

Sigue la distribución H00–H24 del plan. Primero consigue el ciclo completo del señuelo, la centralización de logs y la evidencia del bloqueo DMZ–LAN. Luego habilita HTTPS, SFTP y OpenVPN. Deja tiempo de reserva para ensayar y grabar un único video coherente. El resultado no se cierra con solo contar horas.

Si los recursos del equipo no permiten ejecutar cinco VMs al mismo tiempo, registra esa limitación, mide el consumo de cada VM y usa pruebas por fases. Indica con precisión qué servicios estaban activos al momento de cada prueba. No simules la topología ni edites evidencias.
