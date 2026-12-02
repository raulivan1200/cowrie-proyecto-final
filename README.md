# Cowrie · Proyecto final

Plan de trabajo de 24 horas para montar en VMware un laboratorio aislado de seguridad e integridad, comprobar sus controles y grabar una sola demostración narrada en español con OBS.

## Archivos

- [Plan de 24 horas](PLAN_24_HORAS.md): arquitectura, pasos por hora, comprobaciones y cierre.
- [Instrucciones para Luna](PROMPT_LUNA_24H.md): encargo listo para iniciar el trabajo en un solo chat.
- [Guion de voz](GUION_DEMO.txt): texto en español para generar la narración con Sabina `es-MX`.
- [Generador de voz](scripts/generar-narracion.ps1): crea un WAV local leyendo el guion en voz Sabina.
- [Plantilla de pruebas](plantillas/matriz-pruebas.md): resultados que Luna deberá verificar durante la corrida.
- [Guía entregada](referencias/Guia_Honeypot_Cowrie.pdf): documento base del proyecto.

## Entrega esperada

El resultado final es un video `Demo_Proyecto_Final.mp4` de 6 a 8 minutos con una prueba real del flujo Kali → pfSense → Cowrie, registros en el servidor central, alerta de Suricata, aislamiento de la LAN y servicios HTTPS, SFTP y VPN.

El video, las VMs, las llaves, las contraseñas de prueba, los registros y las capturas se guardan localmente. GitHub contiene los documentos del plan y la guía, no las máquinas virtuales ni los archivos grandes de evidencia.

Este repositorio parte de la guía técnica proporcionada, no de una rúbrica oficial. Cubre sus componentes y pruebas indicados. La calificación final depende de la rúbrica del curso y de los resultados que se obtengan en el laboratorio.
