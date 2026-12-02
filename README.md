# Cowrie · proyecto final

Entrega local para un laboratorio aislado en una VM Kali. La topología usa namespaces de red y nftables; comparte el núcleo Linux y no reemplaza pfSense ni una topología de varias VMs.

## Contenido versionado

- PLAN_24_HORAS.md — plan por hitos para que Luna trabaje en una ventana de hasta 24 h.
- PROMPT_LUNA_24H.md — encargo listo para usar, con el estado inicial y los límites del laboratorio.
- GUION_DEMO.txt — texto de locución por escenas para Microsoft Sabina.
- scripts/generar-narracion.ps1 — genera el WAV por escenas y sincroniza los cues del deck.
- scripts/lab-kali-*.sh — instalación, configuración y pruebas dentro de Kali.
- plantillas/ — formatos para la bitácora y la matriz de pruebas.
- referencias/Guia_Honeypot_Cowrie.pdf — guía de referencia compartida para el proyecto.

## Entrega local

El video OBS, el WAV, la presentación, la matriz completada, la bitácora y la evidencia filtrada se guardan en `entrega/`. Esa carpeta está ignorada por Git y no forma parte de este repositorio público.

## Resultados

Nmap y Hydra probaron el destino WAN virtual. Cowrie registró login y comandos emulados. Suricata generó 61 alertas con reglas locales. rsyslog recibió eventos por TCP 514. nftables bloqueó DMZ→LAN TCP 22/443 y WAN no alcanzó HTTPS/SFTP antes de la VPN. OpenVPN habilitó HTTPS con CA privada y SFTP con SHA-256 coincidente.

Todo se probó dentro de cuatro namespaces de una VM Kali. El colector y el servicio HTTPS/SFTP usan dos direcciones alias dentro del mismo namespace LAN. No se instaló pfSense y no hay VMs separadas para WAN/DMZ/LAN. Revisa la matriz antes de reutilizar resultados; no describas las reglas locales de Suricata como cobertura general.

Este repositorio contiene la documentación y scripts del laboratorio. Los videos, audios, VMs, llaves, credenciales ficticias y logs permanecen locales e ignorados por Git.
