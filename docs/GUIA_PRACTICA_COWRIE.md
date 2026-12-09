# Guía para presentar el laboratorio Cowrie

Para estudiar cada configuración, protocolo y script, consulta la [guía oral con preguntas avanzadas](GUIA_ORAL_TECNICA_COWRIE.html), la [guía técnica de comandos](GUIA_TECNICA_COMANDOS_COWRIE.html) o descarga su [versión Word](GUIA_TECNICA_COMANDOS_COWRIE.docx) o [PDF](../output/pdf/GUIA_TECNICA_COMANDOS_COWRIE.pdf).

## Antes de salir

Abre el [portal de la demo](https://raulivan1200.github.io/cowrie-proyecto-final/demo/) y confirma que cargan la presentación y el video de QA6. Guarda también una copia local de la [presentación](Presentacion-Cowrie.pptx) y del [video de la terminal](../video/QA6_terminal_real.mp4). Si falla el internet en el salón, abre esos archivos desde tu equipo.

Cuando llegues a la diapositiva de evidencia, abre el video del portal o el MP4 que guardaste en tu equipo. No hace falta iniciar Kali ni ejecutar pruebas durante la exposición: el video muestra la pantalla real de la VM y consulta resultados guardados en la corrida del 8 de diciembre.

Ten a la mano el [informe técnico](https://raulivan1200.github.io/cowrie-proyecto-final/docs/INFORME_TECNICO_FINAL.html) y la [evidencia de QA6](https://raulivan1200.github.io/cowrie-proyecto-final/docs/EVIDENCIA_CORRIDA_2026-12-08.html) por si te piden un dato puntual.

## Orden para exponer

Sigue el orden de las diapositivas. Ajusta el tiempo al que te dieron; cuenta el recorrido con tus palabras, sin leer el guion completo.

1. **El señuelo.** Explica que Cowrie recibe intentos de acceso SSH y registra la interacción en una terminal falsa.
2. **La propuesta.** Presenta el diseño previsto de cinco máquinas: Kali, firewall, honeypot en DMZ y dos servidores en LAN. Aclara que esa es la topología propuesta.
3. **La corrida QA6.** Cuenta qué sí se montó: una VM Kali con cuatro espacios de red para WAN, firewall, DMZ y LAN.
4. **El recorrido del tráfico.** Desde WAN, TCP 22 se redirigió a Cowrie en TCP 2222. El acceso administrativo usó OpenSSH real en TCP 2200 desde LAN.
5. **Los registros.** Cowrie y rsyslog guardaron 25 eventos filtrados cada uno; los dos archivos coincidieron byte por byte. Suricata registró 61 coincidencias con reglas locales.
6. **La VPN y los servicios.** OpenVPN abrió una ruta por `tun0`; HTTPS validó un certificado de la CA local y SFTP recuperó el archivo de prueba con el mismo SHA-256.
7. **Lo que falta comprobar.** Explica que los cuatro espacios de red comparten el kernel y los archivos de Kali. Esta corrida no prueba el aislamiento entre cinco máquinas separadas.
8. **La evidencia.** Reproduce el video de la consola. Las consultas muestran salidas guardadas en QA6; el video no repite las pruebas de red.
9. **Cierre.** Resume qué controles se probaron y cuál sería el siguiente paso: montar la topología de cinco máquinas y repetir allí las verificaciones.

## Respuestas cortas si preguntan

**¿Se desplegaron cinco máquinas?** No. La propuesta contempla cinco; QA6 se ejecutó en una sola VM Kali con cuatro espacios de red.

**¿Cowrie es una consola real?** Cowrie es un honeypot: registra la interacción y presenta una consola emulada. El servicio administrativo separado sí fue OpenSSH real.

**¿Fueron 61 ataques?** No. Suricata contó 61 coincidencias con reglas locales. Una conexión puede activar más de una regla.

**¿Qué quedó protegido desde WAN?** En QA6, WAN no alcanzó el SSH administrativo TCP 2200 ni los servicios de LAN en TCP 22/443. La prueba también verificó el acceso por VPN.

**¿Esto demuestra que toda la red es segura?** No. Demuestra los resultados de las pruebas concretas de QA6, en esa VM y con esas reglas. No es una certificación general ni una prueba de aislamiento entre máquinas.

## Si vas a repetir la corrida

Hazlo antes de la presentación, en una VM Kali de laboratorio que puedas restaurar. Desconecta la NIC externa en VMware; no uses Bridge ni apuntes Nmap o Hydra a equipos ajenos. La corrida QA6 ya está hecha, así que puedes saltarte esta parte para exponer.

1. En VMware, apaga la VM y toma una instantánea limpia. Desconecta su adaptador externo; inicia Kali y comprueba que no tenga ruta IPv4 por defecto:

   ```bash
   ip -4 route show default
   ```

   La salida debe quedar vacía. Si muestra una ruta, detente y desconecta la NIC antes de seguir.

2. Descarga el proyecto y entra a su carpeta:

   ```bash
   git clone --branch codex/one-click-cowrie-lab --single-branch https://github.com/raulivan1200/cowrie-proyecto-final.git
   cd cowrie-proyecto-final
   ```

3. Instala las herramientas del laboratorio:

   ```bash
   sudo apt update
   sudo apt install -y git python3-venv python3-dev python3-paramiko \
     libssl-dev libffi-dev build-essential nftables iproute2 suricata rsyslog \
     openvpn openssh-server openssl nmap hydra curl netcat-openbsd
   ```

4. Instala la misma revisión de Cowrie que usó QA6:

   ```bash
   sudo -u kali git clone https://github.com/cowrie/cowrie.git /home/kali/cowrie
   sudo -u kali git -C /home/kali/cowrie checkout ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c
   sudo -u kali bash -lc 'cd /home/kali/cowrie && python3 -m venv cowrie-env && source cowrie-env/bin/activate && python -m pip install --upgrade pip && python -m pip install -e .'
   ```

5. Desde la carpeta del proyecto, inicia el laboratorio:

   ```bash
   sudo -E bash scripts/lab-kali-run-all.sh
   ```

   El script comprueba que no haya una ruta por defecto, instala cuatro espacios de red, inicia los servicios y ejecuta las pruebas internas. Guarda la evidencia en `/home/kali/cowrie-lab-demo/evidence`.

   Si avisa que ya existe `cowrie-wan`, `cowrie-fw`, `cowrie-dmz` o `cowrie-lan`, no intentes forzarlo ni borres interfaces a mano. Restaura la instantánea limpia y vuelve a empezar. El script se detiene para no sobrescribir una corrida previa.

Para conocer los resultados ya verificados, consulta la [evidencia QA6](https://raulivan1200.github.io/cowrie-proyecto-final/docs/EVIDENCIA_CORRIDA_2026-12-08.html). Esta guía describe la corrida que se hizo; la aprobación del profesor y la calificación dependen de la revisión de la materia.
