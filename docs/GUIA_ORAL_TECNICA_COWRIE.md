# Cowrie: guía para explicar el laboratorio

Configuración, fundamentos, scripts y preguntas probables del profesor
Actualizada el 9 de diciembre de 2026

## La explicación en medio minuto

El proyecto prueba un honeypot SSH con Cowrie dentro de una red aislada. También revisa reglas de firewall, alertas de Suricata, envío de eventos con rsyslog y acceso controlado por OpenVPN, HTTPS y SFTP. La corrida QA6 se hizo en una sola VM Kali con cuatro espacios de red; la propuesta de cinco máquinas sigue pendiente de montar. La terminal que aparece en el video es la consola real de Kali, mientras que la terminal que ve un atacante al conectarse a Cowrie es una emulación.

## De dónde viene Cowrie

Cowrie comenzó en **2014 como una bifurcación de Kippo**. Michel Oosterhof inició las extensiones a Kippo durante el verano de 2014 y en julio de 2015 anunció que el proyecto se llamaría Cowrie. La página oficial lo identifica como creador y mantenedor, y señala que el código actual también recibe aportes de una comunidad amplia. Kippo fue el proyecto anterior de Upi Tamminen, conocido como `desaster`.

Una forma precisa de contestar es: “Cowrie empezó en 2014 a partir de Kippo, con el trabajo de Michel Oosterhof. El nombre Cowrie se anunció en 2015; desde entonces el proyecto ha seguido con aportes de la comunidad”. Así no se confunde el inicio del desarrollo con el anuncio del nombre.

Cowrie es un honeypot SSH y Telnet de interacción media a alta. En el modo de shell, simula un sistema Unix con archivos y respuestas de comandos. En el modo proxy, puede observar la actividad en otro sistema. **Este laboratorio usó el modo de shell para SSH; no habilitó Telnet ni probó el modo proxy.** La revisión de Cowrie quedó fijada al commit `ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c` para que una actualización posterior no cambie la corrida.

La [historia oficial de Cowrie](https://cowrie.org/about/) fija el inicio en 2014 y nombra a Michel Oosterhof como creador y mantenedor. En su [anuncio de julio de 2015](https://cowrie.org/blog/2015-07-05-cowrie/), Oosterhof cuenta que empezó a extender Kippo en 2014 y luego cambió el nombre a Cowrie. El [repositorio oficial](https://github.com/cowrie/cowrie) explica sus modos, registros y contribuciones.

## Qué se propuso y qué se ejecutó

La [guía de la práctica](https://raulivan1200.github.io/cowrie-proyecto-final/referencias/Guia_Honeypot_Cowrie.pdf) contempla cinco máquinas. QA6 no llegó a esa topología: usó una VM Kali con cuatro espacios de red. Cada espacio tiene su propia pila de red, pero los cuatro comparten el kernel y el sistema de archivos de Kali. No se crearon namespaces de procesos o de montajes.

| Componente | Diseño de cinco máquinas | Corrida QA6 |
|---|---|---|
| Cliente | Kali Linux en WAN | Namespace `cowrie-wan` dentro de Kali |
| Firewall | pfSense u OPNsense con interfaces WAN, DMZ y LAN | Namespace `cowrie-fw` con `nftables`, Suricata y OpenVPN |
| Honeypot | Ubuntu en DMZ con Cowrie | Cowrie y OpenSSH admin dentro de `cowrie-dmz` |
| Servicios | Ubuntu en LAN con HTTPS, SFTP y CA local | Namespace `cowrie-lan`; direcciones alias para servicios y registros |
| Registros | Ubuntu separado con rsyslog | Receptor rsyslog `10.10.30.20` en el mismo namespace LAN |

Por eso, si te preguntan la configuración de cada VM, aclara que **no hubo cinco VMs configuradas**. A continuación describe la configuración de cada zona virtual dentro de Kali; la columna del diseño muestra lo que faltaría separar en el montaje final.

### Direcciones que sí se configuraron

| Zona | Dirección o ruta | Función en QA6 |
|---|---|---|
| WAN | `192.168.10.50/24`, puerta de enlace `192.168.10.2` | Cliente Nmap, Hydra, OpenVPN y consultas de servicios |
| Firewall, WAN | `192.168.10.2/24` | Recibe SSH TCP 22 y OpenVPN UDP 1194 |
| Firewall, DMZ | `10.10.20.1/24` | Puerta de enlace del honeypot |
| Firewall, LAN | `10.10.30.1/24` | Puerta de enlace de LAN y tráfico autorizado por VPN |
| DMZ | `10.10.20.10/24`, puerta de enlace `10.10.20.1` | Cowrie TCP 2222 y OpenSSH admin TCP 2200 |
| LAN | `10.10.30.20/24` | Receptor rsyslog TCP 514 |
| LAN, alias | `10.10.30.30/24` | HTTPS TCP 443 y OpenSSH/SFTP TCP 22 |
| VPN | `10.8.0.0/24`, interfaz `tun0` | Ruta de cliente hacia `10.10.30.0/24` |

Las interfaces se conectaron con pares `veth`: son cables virtuales entre namespaces. El firewall reenvía tráfico entre las tres redes. La VM Kali anfitriona quedó sin NIC externa y sin ruta IPv4 por defecto; dentro del namespace WAN sí hay una ruta, pero apunta al firewall privado del laboratorio.

### Configuración y motivo de cada componente

| Elemento | Configuración aplicada | Por qué se eligió |
|---|---|---|
| Aislamiento de Kali | NIC externa deshabilitada y sin ruta por defecto en la VM anfitriona | Evita que las pruebas de Nmap y Hydra salgan a otra red. El script se cancela si detecta una ruta externa. |
| Cuatro namespaces | WAN, firewall, DMZ y LAN conectados por `veth` | Permite probar rutas y ACL en una sola VM sin afirmar que sean cuatro máquinas separadas. |
| Cowrie | Ejecutado como usuario `kali`, escucha SSH en TCP 2222 dentro de la DMZ; hostname emulado `srv-contabilidad`; registro JSON | Recoge credenciales y comandos de prueba sin entregar una terminal real del host. El puerto 2222 evita que el servicio del señuelo ocupe directamente el TCP 22 de entrada. |
| nftables | Políticas de entrada y reenvío con denegación por defecto; DNAT de WAN TCP 22 a DMZ TCP 2222; excepciones explícitas para VPN, rsyslog y administración | Hace visible qué flujos se permiten y bloquea el resto. Se usó nftables porque la corrida se ejecutó dentro de Kali, no en pfSense. |
| Suricata | IDS escuchando en `fw-wan` con dos reglas locales de prueba para SYN y SSH establecido | Permite confirmar que el tráfico de entrada se observa. Las reglas son locales y acotadas; no equivalen a una base completa de firmas ni bloquean tráfico. |
| rsyslog | Envío TCP 514 desde DMZ; `imfile` lee el JSON de Cowrie y el receptor lo guarda en LAN | Centraliza eventos en otro namespace para comparar origen y recepción. La prueba usó TCP en una red privada; no configuró TLS para syslog. |
| OpenVPN | Servidor UDP 1194 en el firewall, certificados de cliente/servidor y `tls-auth`; ruta `10.8.0.0/24` hacia LAN | Comprueba una ruta remota autenticada. La regla de firewall limita el acceso por túnel a TCP 22 y 443 de `10.10.30.30`. |
| OpenSSH admin | TCP 2200 en DMZ, solo clave pública, sin contraseña ni usuario root, sin reenvío ni TTY | Separa la administración del señuelo. Se comprobó la clave del servidor y WAN no alcanzó el puerto. |
| HTTPS y CA local | Servidor Python de prueba en TCP 443; certificado firmado por CA local con SAN para `10.10.30.30` y `lab.local`; vigencia de 30 días | Permite probar TLS y validar nombre, emisor y cadena sin depender de un dominio público. La CA solo sirve para este laboratorio. |
| SFTP | Servicio OpenSSH en TCP 22 de `10.10.30.30`, autenticación por clave y archivo de prueba sin datos reales | Comprueba transferencia de archivos sobre SSH. `SHA-256` compara el archivo enviado con el recuperado. |
| Credenciales y llaves | Contraseña falsa aleatoria y llaves de laboratorio en una carpeta privada local, excluida de la entrega | Permite probar autenticación sin usar claves, cuentas ni contraseñas reales. |

### Reglas de firewall que sí se probaron

- Entrada al firewall: política `drop`; se permite OpenVPN UDP 1194 y tráfico de conexiones ya establecidas.
- Reenvío: política `drop`; se admiten respuestas `established,related`; WAN TCP 22 se traduce y pasa a Cowrie en DMZ TCP 2222.
- DMZ a LAN: se permite solo rsyslog TCP 514 hacia `10.10.30.20`; el resto se bloquea, incluidos TCP 22 y 443.
- LAN a DMZ: se permite SSH administrativo TCP 2200 hacia `10.10.20.10`.
- VPN (`tun0`) a LAN: se permiten solo TCP 22 y 443 hacia `10.10.30.30`.

Las dos reglas locales de Suricata usan los identificadores `sid:2026120201` para el SYN SSH entrante y `sid:2026120202` para tráfico SSH TCP establecido hacia el servidor. Suricata escucha `fw-wan`; estas reglas sirven para demostrar observación del flujo de prueba, no cobertura amplia de ataques.

La topología propuesta de cinco máquinas conserva la separación lógica: Kali para generar pruebas, pfSense u OPNsense para firewall/Suricata/OpenVPN, Ubuntu con Cowrie en DMZ, Ubuntu con HTTPS/SFTP en LAN y Ubuntu con rsyslog en LAN. Los servicios y puertos se parecen a QA6, pero moverlos a VMs distintas requiere montar esas VMs, configurar sus NICs y repetir las pruebas. No hay evidencia de que esa etapa ya esté hecha o aprobada por el profesor.

## Protocolos y puertos

| Protocolo | Puerto o interfaz | Uso aquí | Aclaración para la exposición |
|---|---|---|---|
| SSH | TCP 22 en WAN | El firewall recibe la conexión y la redirige con DNAT a Cowrie TCP 2222 | WAN ve el puerto estándar de SSH; Cowrie escucha detrás del firewall en otro puerto. |
| SSH | TCP 2222 en DMZ | Cowrie recibe la sesión y presenta el shell emulado | No es OpenSSH ni una sesión de shell del sistema anfitrión. |
| SSH | TCP 2200 en DMZ | OpenSSH real para administración desde LAN | Está separado de Cowrie y se autentica con clave. La prueba ejecutó `id -un`. |
| SFTP sobre SSH | TCP 22 en LAN | El cliente transfiere el archivo de prueba al servicio interno | SFTP no es FTP; funciona dentro de SSH. En esta corrida se accedió por la ruta de VPN. |
| OpenVPN | UDP 1194 | El cliente crea `tun0` y recibe ruta hacia LAN | La VPN autentica el túnel; las ACL siguen decidiendo a qué servicios puede llegar. |
| HTTPS sobre TLS | TCP 443 | Respuesta del servidor Python y validación con CA local | Se verificó la CA y el nombre del certificado, no se omitió la validación con `-k`. |
| Syslog | TCP 514 | rsyslog recibe eventos reenviados desde DMZ | Se probó transporte TCP en red aislada; no se cifró el canal con TLS. |
| IPv4, `veth`, `tun0` | Sin puerto | Conectan namespaces y el túnel | No son aplicaciones: son interfaces y rutas de red. |

El cliente primero probó WAN sin VPN para confirmar bloqueos. Luego conectó OpenVPN y verificó la ruta a LAN. La prueba adicional de túnel SSH abrió `127.0.0.1:8443` hacia HTTPS y configuró `PermitOpen` para permitir solo `10.10.30.30:443` a través de ese túnel SSH.

## Qué hace cada archivo de scripts

### Abrir el demo

- **`ABRIR-DEMO.bat`** abre `demo/index.html` con el navegador predeterminado de Windows. No inicia Kali ni la red.
- **`abrir-demo.sh`** hace lo mismo en Linux/macOS con `xdg-open` u `open`. Si no encuentra ninguno, imprime la ruta local para abrirla a mano.

### Montar y probar QA6

- **`scripts/lab-kali-run-all.sh`** coordina la corrida. Comprueba que se ejecute como root, revisa dependencias y busca Cowrie en `/home/kali/cowrie`. Comprueba que Kali no tenga ruta IPv4 por defecto y llama a los cuatro scripts siguientes en orden. `COWRIE_LAB_DIR` cambia dónde guarda evidencia, registros y llaves.
- **`scripts/lab-kali-netns-up.sh`** crea `cowrie-wan`, `cowrie-fw`, `cowrie-dmz` y `cowrie-lan`; conecta pares `veth`, asigna direcciones, activa el reenvío IPv4, instala reglas nftables y arranca Suricata con dos reglas locales. Guarda `topology.txt` y el primer volcado de reglas. Se detiene si ya existe un namespace del laboratorio; no lo reemplaza.
- **`scripts/lab-kali-services-up.sh`** conserva copias de la configuración original de Cowrie, genera una contraseña ficticia aleatoria, limita los permisos de archivos privados, configura Cowrie en TCP 2222 y arranca el proceso como usuario `kali`. También crea la configuración del rsyslog emisor y receptor, los valida y los arranca.
- **`scripts/lab-kali-optional-services-up.sh`** crea o reutiliza llaves locales, certificados y llaves de host/cliente; configura OpenVPN, OpenSSH admin, SFTP y HTTPS; valida los archivos de OpenSSH y los certificados; después comprueba qué puertos quedaron escuchando. Las llaves privadas se quedan en `private`.
- **`scripts/lab-kali-integration-tests.sh`** ejecuta la matriz interna: Nmap a WAN TCP 22, Hydra con dos contraseñas inventadas, una sesión SSH emulada por Paramiko, intentos que deben bloquearse sin VPN, rutas OpenVPN, SSH admin desde LAN, HTTPS con validación de CA, túnel SSH con `PermitOpen`, transferencia SFTP y hashes. Al final filtra campos de los registros y guarda las reglas nftables posteriores a las pruebas.

Los cuatro scripts del laboratorio se lanzan desde `lab-kali-run-all.sh`; no conviene llamarlos individualmente salvo que se esté reparando una corrida. Deben ejecutarse solo en Kali aislada y contra las direcciones privadas de este montaje.

### Grabar la consola y preparar el video

- **`scripts/demo-terminal-qa6.sh`** lee salidas guardadas en `/home/kali/cowrie-lab-qa6-20261208/evidence/` y muestra `ip netns list`. Ejecuta `cat` sobre topología, corrida, reglas, bloqueos, SSH admin y servicios. No lanza Nmap, Hydra ni las pruebas de red. Esta ruta está fijada al QA6 original.
- **`scripts/capturar-terminal-qa6.ps1`** usa `vmrun` para copiar ese guion a Kali, abrirlo en una consola virtual con `openvt` y capturar cuadros directamente desde VMware. Requiere VM encendida, VMware Workstation/Tools, FFmpeg y contraseña de Kali. Al usarla de nuevo se solicita una contraseña segura, pero VMware recibe texto legible durante la operación; no la escribas en una captura ni la publiques.
- **`scripts/generar-video-demo.ps1`** toma los cuadros reales, lee `video/demo-qa6.json`, genera voz con `Microsoft Raul`, alinea el audio con los cuadros y crea el MP4, subtítulos VTT y portada. Requiere FFmpeg/FFprobe y la voz configurada en Windows. Si la voz dura más que los cuadros, repite el último cuadro para cubrir el cierre. El audio del MP4 final no es Loquendo.
- **`scripts/generar-narracion.ps1`** es otra ruta, separada del MP4 final de QA6. Lee `GUION_DEMO.txt`, usa `Microsoft Sabina Desktop` y prepara un WAV y sincronización para `entrega/demo-cowrie.html`. No es el paso que generó el video actual de la página.

Hay dos rutas de evidencia que no debes confundir: el runner de QA6 guarda por defecto en `/home/kali/cowrie-lab-demo/evidence`; el guion que produjo el video consulta la carpeta fija `/home/kali/cowrie-lab-qa6-20261208/evidence`. Por eso el video lee la corrida QA6 ya guardada; ejecutar hoy el runner no cambia automáticamente ese video.

## Fundamentos que conviene dominar

- **Honeypot:** servicio señuelo que atrae o recibe interacciones para registrar cómo se comporta el cliente. En este proyecto el foco es SSH.
- **Interacción media:** el visitante puede ejecutar comandos contra una emulación creíble, pero las respuestas salen del programa y del sistema de archivos falso. No es una shell real del servidor.
- **DMZ y segmentación:** separan servicios expuestos de la red interna. Las ACL definen qué conexiones cruzan; tener subredes distintas por sí solo no basta.
- **Denegación por defecto:** firewall bloquea si una regla no permite expresamente el flujo. El estado `established,related` admite respuestas de conexiones ya aceptadas.
- **DNAT:** cambia destino/puerto antes de entregar el paquete. En QA6, WAN TCP 22 llega a Cowrie TCP 2222.
- **IDS e IPS:** un IDS observa y alerta; un IPS puede bloquear en línea. Suricata se usó como IDS, no como bloqueo.
- **VPN y túnel SSH:** OpenVPN crea una interfaz y una ruta entre redes; el túnel SSH reenvía un puerto concreto dentro de una conexión SSH. Son capas distintas.
- **PKI y certificado:** una CA firma un certificado; el cliente comprueba la firma y el nombre/SAN antes de confiar en el servidor. La CA del laboratorio no tiene confianza pública.
- **Clave de host SSH:** identifica al servidor SSH; la clave de usuario autentica al cliente. En la prueba se comprobaron ambas piezas.
- **SFTP:** transferencia de archivos sobre SSH, no FTP plano. Su puerto es el del servicio SSH que lo ofrece.
- **Syslog:** formato y método de envío de eventos. TCP ayuda a entregar el flujo de manera ordenada, pero en este montaje no se configuró cifrado TLS.
- **SHA-256:** resumen criptográfico útil para comparar bytes. Si dos archivos dan el mismo hash, la prueba respalda que son iguales; por sí solo no dice quién creó el archivo ni autentica su origen.
- **Namespace de red:** separa interfaces, rutas y reglas de red; comparte kernel con el sistema que lo aloja. Una VM agrega separación de kernel, pero la fortaleza real también depende del hipervisor y su configuración.
- **`/24`, ruta y puerta de enlace:** `/24` deja 256 direcciones IPv4 en la subred (254 utilizables en el uso común); la ruta indica por dónde sale un destino y la puerta de enlace es el siguiente salto.
- **`veth` y `tun0`:** un par `veth` conecta dos interfaces virtuales como si fueran un cable. `tun0` es una interfaz de capa 3 que transporta paquetes IP del túnel VPN.
- **Reproducibilidad:** fijar el commit de Cowrie permite repetir la misma revisión; las reglas, paquetes del sistema y entorno también deben registrarse para una repetición completa.

## Resultados de QA6 y cómo interpretarlos

| Resultado observado | Qué puedes afirmar | Qué no puedes afirmar |
|---|---|---|
| Nmap encontró el camino WAN TCP 22 con DNAT a Cowrie TCP 2222 | Esa regla y ese servicio respondieron en la corrida aislada | Que todos los servicios o puertos estén seguros |
| Hydra usó dos contraseñas ficticias y encontró una válida | Cowrie registró una autenticación de prueba y permitió mostrar una sesión emulada | Que se comprometió un servidor real |
| SSH admin TCP 2200 aceptó clave desde LAN; WAN quedó bloqueada | La autenticación y la ACL se verificaron entre namespaces | Que la administración esté aislada en una VM independiente |
| 25 eventos filtrados por Cowrie y 25 por rsyslog coincidieron byte por byte | El origen y el receptor conservaron los mismos campos filtrados de esta corrida | Que se hayan contado 25 ataques distintos o que rsyslog use TLS |
| Suricata anotó 61 coincidencias con reglas locales | El sensor vio tráfico que cumplía las dos reglas locales de prueba | Que fueran 61 ataques, 61 conexiones o una medida general de eficacia |
| DMZ no alcanzó LAN TCP 22/443; sí pudo enviar eventos TCP 514 | Las reglas probaron esos flujos específicos | Que todo tráfico posible entre DMZ y LAN quede cubierto por una evaluación amplia |
| OpenVPN abrió `tun0`; HTTPS validó CA; SFTP recuperó un archivo con hash coincidente | La ruta VPN, la validación TLS local y la transferencia de prueba funcionaron | Que la CA sea pública o que el protocolo se haya sometido a auditoría criptográfica |
| La corrida QA6 terminó con código 0 el 8 de diciembre de 2026 | Los controles incluidos en ese script finalizaron sin error | Que todo riesgo esté eliminado o que la práctica tenga una calificación aprobada |

Las reglas locales de Suricata son dos: una marca el SYN SSH entrante y otra una sesión TCP SSH establecida. La misma conversación puede generar varias coincidencias. Para medir eficacia harían falta pruebas más amplias, reglas identificadas por versión, una línea base, falsos positivos/negativos y correlación por flujo/tiempo.

## Preguntas probables y avanzadas

No memorices cada respuesta palabra por palabra. Quédate con la distinción entre lo propuesto y lo ejecutado, y responde con el dato concreto que sí medimos.

### Historia y funcionamiento

**1. ¿Quién creó Cowrie y en qué año?**

El proyecto empezó en 2014 como fork de Kippo, con extensiones de Michel Oosterhof. El anuncio que le dio el nombre Cowrie es de julio de 2015.

**2. ¿Quién hizo Kippo?**

Kippo fue obra de Upi Tamminen, conocido como `desaster`. Cowrie continuó ese trabajo y añadió capacidades de registro y protocolos.

**3. ¿Por qué usar un honeypot?**

Para observar intentos que llegan a un servicio señuelo, registrar las credenciales y comandos probados y estudiar ese comportamiento. No sustituye un firewall ni es un servidor de producción.

**4. ¿Qué interacción ofrece Cowrie?**

En modo shell responde con una emulación de Unix y un sistema de archivos falso. Cowrie también tiene un modo proxy, pero no se usó aquí.

**5. ¿Cowrie ejecuta los comandos del atacante en Kali?**

La sesión de este proyecto usa la shell emulada de Cowrie. No entrega el shell de Kali ni del sistema anfitrión. Aun así, el host y la VM deben mantenerse aislados.

**6. ¿Cowrie acepta Telnet? ¿Lo probaron?**

El proyecto Cowrie también soporta Telnet, pero esta configuración habilitó y probó SSH. No voy a presentar Telnet como parte de QA6.

**7. ¿Qué versión usamos?**

Una revisión concreta de Cowrie fijada por commit: `ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c`. Lo hicimos para conservar la base de la corrida.

**8. ¿La comunidad sigue manteniendo Cowrie?**

Sí. La página oficial lo atribuye a Michel Oosterhof como creador/mantenedor y también reconoce una comunidad de contribuyentes. No sería correcto decir que él escribió por sí solo todo el código actual.

### Topología y configuración

**9. ¿Cuántas VMs quedaron montadas?**

Una VM Kali. Dentro creamos cuatro namespaces de red; no son cuatro VMs ni cinco servidores separados.

**10. ¿Qué pide la topología propuesta?**

Cinco máquinas: Kali, pfSense u OPNsense, Ubuntu con Cowrie en DMZ, Ubuntu con HTTPS/SFTP en LAN y Ubuntu con rsyslog en LAN. Es diseño propuesto; QA6 no lo desplegó.

**11. ¿Qué se configuró en vez de cinco VMs?**

Cuatro namespaces dentro de Kali con direcciones, interfaces `veth`, rutas y reglas nftables. Cowrie y OpenSSH quedaron en DMZ; rsyslog y los servicios de prueba, en LAN.

**12. ¿Por qué usaron namespaces?**

Permitieron probar rutas y reglas en una VM sin sacar paquetes a una red externa. Sirven para simular segmentos, pero comparten kernel y archivos, por eso no prueban aislamiento de máquinas.

**13. ¿Namespace es lo mismo que VM o Docker?**

No. Un namespace de red separa interfaces y rutas; todos siguen bajo el kernel de Kali. Una VM tiene su propio sistema invitado y kernel. Docker combina varios namespaces y otras funciones, pero tampoco es idéntico a una VM.

**14. ¿Dónde quedó pfSense?**

No se instaló. El firewall que sí se probó fue nftables dentro del namespace `cowrie-fw`. pfSense/OPNsense está en la arquitectura propuesta.

**15. ¿Por qué nftables?**

Porque permite escribir y guardar reglas de Linux para NAT y filtrado en esta corrida de Kali. No demuestra que esas reglas ya estén migradas o verificadas en pfSense.

**16. ¿Cómo evitaron probar fuera del laboratorio?**

Se deshabilitó la NIC externa de Kali y se comprobó que la VM no tuviera ruta IPv4 por defecto. El script vuelve a comprobarlo y se detiene si encuentra una.

**17. ¿La WAN tiene una ruta por defecto?**

El host Kali no tiene ruta externa. El namespace WAN sí apunta a `192.168.10.2`, la dirección privada del firewall del laboratorio.

**18. ¿Para qué sirve la DMZ?**

Coloca el servicio señuelo en un segmento distinto de LAN y permite definir qué cruces se autorizan. La ventaja de separación entre equipos quedó limitada porque en QA6 todo comparte la misma VM.

**19. ¿Por qué el colector y HTTPS/SFTP tienen dos direcciones en LAN?**

`10.10.30.20` y `10.10.30.30` son alias en la misma interfaz del mismo namespace. Representan roles distintos para probar reglas; no son servidores independientes.

**20. ¿Qué usuario ejecuta Cowrie?**

El arranque usa `runuser -u kali`, así que el proceso Cowrie no corre como root. Los scripts de red sí requieren privilegios para crear interfaces y reglas.

**21. ¿Por qué el acceso al señuelo entra por 22 y Cowrie escucha en 2222?**

El cliente usa el puerto SSH habitual. El firewall hace DNAT a TCP 2222 en DMZ, donde escucha Cowrie. Así se puede separar el puerto de entrada del puerto interno del servicio.

**22. ¿Por qué OpenSSH admin está en TCP 2200?**

Para distinguir la administración real de Cowrie y controlar ese camino por separado. nftables solo acepta ese acceso desde LAN; WAN no lo alcanzó.

**23. ¿Qué limita el SSH de administración?**

Clave pública, cuenta `kali`, sin autenticación por contraseña, sin root, sin reenvío, sin túneles, sin TTY y con verificación de host key. La prueba ejecutó un comando remoto y confirmó el usuario.

### Protocolos y controles

**24. ¿Qué hace el DNAT?**

Cambia el destino de una conexión entrante. En este caso, TCP 22 a `192.168.10.2` pasa a `10.10.20.10:2222` para llegar a Cowrie.

**25. ¿Por qué denegar por defecto?**

Si no hay una regla explícita, el paquete no pasa. Luego se permiten flujos concretos, como rsyslog desde DMZ, administración desde LAN y servicios de LAN por VPN.

**26. ¿Qué permite la ACL de DMZ a LAN?**

Bloquea TCP 22 y 443 desde DMZ a `10.10.30.30`, pero permite TCP 514 hacia el colector `10.10.30.20`. Se probaron esos tres casos.

**27. ¿Suricata bloquea tráfico?**

No en esta corrida. Se usó como IDS escuchando la interfaz `fw-wan`; observa y registra coincidencias. El filtrado lo realiza nftables.

**28. ¿Qué detectó Suricata?**

Dos reglas locales: `sid:2026120201` marca el SYN SSH entrante y `sid:2026120202` una sesión TCP SSH establecida. Los 61 registros son coincidencias de esas reglas en QA6, no 61 ataques diferentes.

**29. ¿Las 61 alertas demuestran la eficacia de Suricata?**

No. Demuestran que esas reglas observaron tráfico de la prueba. Para evaluar eficacia se necesita una matriz más amplia, medir falsos positivos y negativos y correlacionar las alertas con flujos y resultados.

**30. ¿Qué hace rsyslog en el proyecto?**

Lee el archivo JSON de Cowrie en DMZ con `imfile`, lo envía por TCP 514 y el receptor lo guarda en LAN. En QA6 se compararon los eventos filtrados de ambos lados.

**31. ¿El canal de rsyslog está cifrado?**

No. Se usó TCP 514 sobre la red privada aislada. En un despliegue real habría que proteger el canal con TLS y autenticación, además de mantener las ACL.

**32. ¿Qué significan los 25 eventos?**

Son líneas filtradas del origen Cowrie y del receptor rsyslog; los archivos coinciden byte por byte. No son 25 ataques independientes. El SHA-256 de la pareja filtrada, documentado en la evidencia, es `5fbf5e8de1a439e662c8bc8896c4ede733909355fb40e00de438a8205aaa4ebc`.

**33. ¿Qué aporta OpenVPN?**

Da al cliente una interfaz `tun0`, autentica el túnel con certificados y abre una ruta a LAN. Luego nftables restringe el acceso a los servicios permitidos.

**34. ¿Por qué UDP 1194?**

Es el puerto configurado para el transporte de OpenVPN en esta práctica. No se compararon UDP y TCP ni se midió rendimiento; no presentaría esa elección como resultado de un benchmark.

**35. ¿OpenVPN da acceso completo a la red?**

No según las reglas de QA6: se permitió desde `tun0` únicamente TCP 22 y 443 de `10.10.30.30`. La autorización depende de la ACL, no solo de conectarse a la VPN.

**36. ¿En qué se diferencia el túnel SSH de OpenVPN?**

OpenVPN conecta una ruta de red por `tun0`. El reenvío SSH lleva una conexión TCP a un destino y puerto concreto; aquí se limitó a HTTPS TCP 443.

**37. ¿Por qué usar una CA local?**

Para emitir y validar certificados dentro del laboratorio sin un dominio público. La validación comprueba una CA conocida y el SAN; fuera de la práctica esa CA no es confiable por defecto.

**38. ¿Qué comprueba el SAN?**

Que el nombre o IP que usa el cliente coincida con lo que dice el certificado. Aquí se probaron `lab.local` y `10.10.30.30`.

**39. ¿Qué diferencia hay entre la host key SSH y el certificado HTTPS?**

La host key identifica el servidor SSH durante la negociación del protocolo. El certificado HTTPS vincula una clave TLS con un nombre y una CA. Ambos ayudan a detectar suplantación, pero pertenecen a protocolos distintos.

**40. ¿SFTP es FTP?**

No. SFTP corre sobre SSH. En la prueba se conectó al servicio OpenSSH de LAN por TCP 22 y se transfirió un archivo de prueba.

**41. ¿Qué demuestra SHA-256 en la transferencia?**

Que el archivo recuperado coincide con el enviado, dentro de la comparación hecha. Un hash no cifra ni demuestra por sí solo quién originó el archivo.

### Pruebas, evidencia y límites

**42. ¿Qué hizo Nmap?**

Probó el único destino del laboratorio, `192.168.10.2:22`, con SYN scan y detección de servicio. La regla DNAT dirigía ese flujo a Cowrie.

**43. ¿Hydra atacó una cuenta real?**

No. Usó el usuario `demo` y dos contraseñas inventadas, una generada para Cowrie. La prueba se detuvo al encontrar la coincidencia esperada dentro de la red aislada.

**44. ¿Qué comandos se ejecutaron dentro de Cowrie?**

La sesión de prueba envió `ls`, `whoami`, `cat /etc/passwd` y `uname -a` a la shell emulada, y Cowrie registró esa interacción.

**45. ¿Cómo se verificó el SSH admin?**

Desde LAN, el cliente exigió una clave privada, comprobó la host key conocida y ejecutó `id -un`. La salida identificó al usuario `kali` del servicio admin.

**46. ¿Qué muestra el video de la terminal?**

Una captura directa de la pantalla de Kali en VMware. El guion consulta archivos guardados de QA6; no repite Nmap, Hydra, VPN ni las demás pruebas. Cowrie sigue siendo una emulación aunque la consola de Kali grabada sea real.

**47. ¿Por qué el video no es una simulación?**

Los fotogramas salen de `vmrun captureScreen` sobre la VM. Dentro de la consola, los comandos consultan las salidas de la corrida guardadas en Kali; el video no dibuja una ventana falsa.

**48. ¿Qué significa que QA6 terminó con código 0?**

Que el script integrado llegó al final sin reportar error en los controles que ejecuta. No demuestra que se hayan probado todos los riesgos.

**49. ¿Qué falta para validar la arquitectura como se propuso?**

Levantar las cinco VMs con sus segmentos separados, configurar pfSense u OPNsense, separar los servidores de servicios y logs y repetir la misma matriz entre equipos.

**50. ¿Qué no se comprobó?**

No se instaló pfSense, no se probaron cinco VMs, no se midió eficacia general de Suricata, no se hizo una campaña prolongada y no se verificó una rúbrica vigente ni aprobación escrita del profesor.

**51. ¿Qué mejorarías en una segunda versión?**

Separaría las VMs, protegería syslog con TLS, ampliaría las reglas de Suricata y guardaría identificadores de flujo y tiempos comunes para correlacionar firewall, IDS y Cowrie.

**52. ¿Cómo demostrarías que los registros no se alteraron?**

QA6 comparó las copias filtradas y guardó sus hashes. Para una cadena de custodia más fuerte agregaría firma digital o un repositorio inmutable, sellos de tiempo y hashes del entorno y scripts.

**53. ¿Por qué fijar el commit de Cowrie?**

Para que la misma versión no cambie por descargar el código más reciente. Una repetición exacta también debe fijar versiones de paquetes, reglas y configuración.

**54. ¿Una red separada ya garantiza seguridad?**

No. Las rutas y ACL deben estar bien configuradas; además, namespaces comparten el kernel. La prueba valida flujos concretos, no una garantía total.

**55. ¿Qué dirías si preguntan si el sistema es seguro?**

“La corrida comprobó estos controles en un laboratorio aislado. No es una auditoría completa ni prueba la topología de cinco VMs”.

**56. ¿Qué responder si preguntan por la calificación o aprobación?**

“No tengo una aprobación escrita ni una rúbrica actual verificada. Puedo mostrar el alcance y la evidencia, pero la calificación la determina el profesor”.

**57. ¿Qué versión exacta de Kali se usó?**

La evidencia guardada identifica el equipo como Kali QA, pero no conserva la versión exacta de la imagen o del sistema operativo. No la inventes. Sí tenemos fijado el commit de Cowrie.

**58. ¿Qué significa `/24` en esas direcciones?**

Es la longitud del prefijo de red: los primeros 24 bits identifican la subred. En una red IPv4 común quedan 254 direcciones de host utilizables.

**59. ¿Qué diferencia hay entre `veth` y `tun0`?**

`veth` conecta dos namespaces como un cable virtual. `tun0` representa la interfaz IP creada por OpenVPN para el túnel.

**60. ¿Por qué el video consulta evidencia en lugar de volver a atacar?**

Para mostrar los resultados exactos de QA6 sin alterar archivos ni volver a ejecutar Nmap, Hydra o los servicios durante la presentación. La captura de VMware es real; los resultados consultados son los guardados en esa corrida.

**61. ¿La corrida se puede repetir exactamente solo con el commit de Cowrie?**

No. El commit fija Cowrie, pero una repetición idéntica también exige registrar Kali, versiones de paquetes, reglas y configuración. Algunas herramientas se instalaron desde los repositorios del sistema.

**62. ¿La voz del video es Loquendo?**

No. El MP4 actual usa la voz `Microsoft Raul`, configurada en `video/demo-qa6.json`. `generar-narracion.ps1` es otra ruta y usa `Microsoft Sabina Desktop`.

## Frases que te mantienen en el alcance

- “La propuesta contempla cinco máquinas; lo que probamos fue una VM Kali con cuatro namespaces”.
- “Cowrie simula el shell. El OpenSSH de administración sí es un servicio real, pero también corre dentro de la misma VM”.
- “Las 61 son coincidencias de reglas locales, no 61 ataques únicos”.
- “Los 25 eventos filtrados coinciden en origen y receptor; eso valida esta transferencia de registros”.
- “El video muestra la consola real de Kali consultando la evidencia guardada; no vuelve a ejecutar las pruebas”.
- “Esto es evidencia de la corrida QA6, no una certificación ni una promesa de seguridad general”.

## Fuentes y archivos del proyecto

- [Cowrie, historia y equipo](https://cowrie.org/about/).
- [Anuncio de Cowrie escrito por Michel Oosterhof, 5 de julio de 2015](https://cowrie.org/blog/2015-07-05-cowrie/).
- [Repositorio y descripción técnica oficial de Cowrie](https://github.com/cowrie/cowrie).
- [Guía de la práctica con la topología propuesta](https://raulivan1200.github.io/cowrie-proyecto-final/referencias/Guia_Honeypot_Cowrie.pdf).
- [Guía práctica para preparar la exposición](https://raulivan1200.github.io/cowrie-proyecto-final/docs/GUIA_PRACTICA_COWRIE.html).
- [Informe técnico del laboratorio](https://raulivan1200.github.io/cowrie-proyecto-final/docs/INFORME_TECNICO_FINAL.html).
- [Resultados de la corrida QA6](https://raulivan1200.github.io/cowrie-proyecto-final/docs/EVIDENCIA_CORRIDA_2026-12-08.html).
- [Script que coordina la corrida](https://github.com/raulivan1200/cowrie-proyecto-final/blob/codex/one-click-cowrie-lab/scripts/lab-kali-run-all.sh).
