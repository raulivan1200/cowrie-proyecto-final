# Cowrie por dentro: guía de comandos y componentes

Guía técnica del laboratorio QA6
Actualizada el 9 de diciembre de 2026

## Para qué sirve

Esta guía recorre los comandos que montan y prueban el laboratorio. Explica Bash, namespaces, nftables, Suricata, Cowrie, rsyslog, OpenVPN, OpenSSH, certificados, Nmap, Hydra y la evidencia de cada prueba. Acompaña la [guía oral](GUIA_ORAL_TECNICA_COWRIE.html), con más detalle para preguntas técnicas.

La corrida QA6 documentada se hizo en **una VM Kali con cuatro namespaces de red**. Comparten kernel y sistema de archivos. La arquitectura de cinco VMs con pfSense u OPNsense es la propuesta, no el montaje probado.

Los comandos de red requieren root y modifican interfaces y reglas dentro de cowrie-fw. La instrucción **flush ruleset** borra las reglas del namespace donde se ejecuta; copiarla al anfitrión o a otro firewall puede borrar reglas ajenas. Ejecuta Nmap e Hydra solo contra direcciones privadas de esta práctica.

## Recorrido de ejecución

El punto de entrada es:

```bash
sudo bash scripts/lab-kali-run-all.sh
```

El lanzador comprueba dependencias y que Kali no tenga ruta IPv4 por defecto. Luego llama cuatro etapas:

1. **lab-kali-netns-up.sh:** crea WAN, firewall, DMZ y LAN; conecta interfaces virtuales; instala nftables y arranca Suricata.
2. **lab-kali-services-up.sh:** prepara Cowrie y el envío de registros con rsyslog.
3. **lab-kali-optional-services-up.sh:** prepara certificados, OpenVPN, SSH admin, SFTP y HTTPS.
4. **lab-kali-integration-tests.sh:** ejecuta la matriz y guarda evidencia filtrada.

El video usa **demo-terminal-qa6.sh**, que muestra resultados guardados. No vuelve a ejecutar la matriz.

## Bash: símbolos que aparecen

| Símbolo o forma | Qué significa aquí |
|---|---|
| **#!/usr/bin/env bash** | Busca Bash en el entorno y lo usa para interpretar el archivo. |
| **set -euo pipefail** | Detiene el script ante fallos no controlados, variables sin definir y fallos dentro de tuberías. |
| **set -Eeuo pipefail** | Añade herencia de trampas ERR; estos scripts no definen una trampa ERR, así que el control principal viene de e, u y pipefail. |
| **$VAR** | Sustituye el valor de una variable de shell. |
| **$(comando)** | Ejecuta un comando y sustituye el texto por su salida. |
| **"$VAR"** | Expande la variable como un solo argumento aunque contenga espacios. |
| **> / >>** | Redirigen salida: uno crea o reemplaza; dos agregan al final. |
| **2>&1** | Manda errores al mismo destino que la salida normal. |
| **barra vertical** | Conecta la salida de un comando con la entrada del siguiente. |
| **&&** | Ejecuta lo siguiente solo si lo anterior terminó bien. |
| **doble barra vertical** | Ejecuta lo siguiente si lo anterior falló. comando seguido de true ignora el fallo a propósito. |
| **&** | Deja un proceso en segundo plano. |
| **"$@"** | Reenvía los argumentos recibidos conservando sus límites. |
| **exit N** | Termina el script. Cero suele indicar éxito; otros valores identifican fallos. |

La opción e de Bash no detiene cualquier error sin excepción. Los errores evaluados en un if, o seguidos por true mediante ||, se manejan de forma intencional para probar bloqueos o guardar diagnósticos.

## Preparación inicial de Kali

La instalación de paquetes se hace antes de aislar la VM:

```bash
sudo apt update
sudo apt install -y git python3-venv python3-dev python3-paramiko \
  libssl-dev libffi-dev build-essential nftables iproute2 suricata rsyslog \
  openvpn openssh-server openssl nmap hydra curl netcat-openbsd
```

- **sudo:** ejecuta como administrador.
- **apt update:** actualiza el índice de paquetes; todavía no instala nada.
- **apt install -y:** instala los paquetes y acepta la confirmación automáticamente.
- **git:** descarga la fuente de Cowrie.
- **python3-venv, python3-dev, python3-paramiko:** entorno Python, herramientas de desarrollo y biblioteca SSH de la matriz.
- **libssl-dev, libffi-dev, build-essential:** dependencias de desarrollo de algunos paquetes Python.
- **nftables, iproute2:** firewall y herramientas de red para rutas, interfaces y namespaces.
- **suricata, rsyslog, openvpn, openssh-server, openssl:** sensor, registros, VPN, servicio SSH y utilidades de certificados.
- **nmap, hydra, curl, netcat-openbsd:** pruebas de puertos, autenticación ficticia y conectividad.

El README fija la revisión de Cowrie usada en QA6:

```bash
sudo -u kali git clone https://github.com/cowrie/cowrie.git /home/kali/cowrie
sudo -u kali git -C /home/kali/cowrie checkout ce7cbcb4fa7fdaf6e9d6f453013ce116efd5f79c
sudo -u kali bash -lc 'cd /home/kali/cowrie && python3 -m venv cowrie-env && source cowrie-env/bin/activate && python -m pip install --upgrade pip && python -m pip install -e .'
```

- **sudo -u kali:** crea archivos como el usuario de servicio, no como root.
- **git clone:** descarga el repositorio en la ruta indicada.
- **git -C RUTA checkout SHA:** trabaja en esa carpeta y fija el commit usado.
- **bash -lc:** inicia Bash de login y ejecuta el texto indicado.
- **python3 -m venv cowrie-env:** crea un entorno Python aislado.
- **source .../activate:** hace que los siguientes comandos usen ese entorno.
- **python -m pip install --upgrade pip:** actualiza pip dentro del entorno.
- **python -m pip install -e .:** instala Cowrie en modo editable desde la carpeta actual.

## El lanzador lab-kali-run-all.sh

El script calcula la raíz del proyecto desde su propia ruta. El directorio de evidencia usa COWRIE_LAB_DIR si existe; si no, usa /home/kali/cowrie-lab-demo. Exporta esa variable para que los scripts hijos compartan la ubicación.

Si no corre como root, se reinicia con **sudo -E**. La opción E conserva las variables de entorno permitidas por sudo; **exec** sustituye el proceso actual por el shell elevado.

El bucle de dependencias busca cada programa con **command -v**. Si no lo encuentra, agrega el nombre a una lista; al final imprime los faltantes y termina con código 2. Después comprueba que Cowrie exista y sea ejecutable en /home/kali/cowrie/cowrie-env/bin/cowrie; si falta, termina con código 3.

La condición **ip -4 route show default | grep -q .** busca una ruta IPv4 por defecto en Kali. Si encuentra una, termina con código 4. Esto evita iniciar cuando la VM conserva una ruta externa. También hay que desconectar la NIC externa de VMware y verificar la topología.

Al final llama los cuatro scripts en orden. Si una etapa falla, **set -e** impide continuar como si hubiera funcionado. Los mensajes 1/4, 2/4 y siguientes solo muestran el avance.

## ip: crear los espacios de red

Un namespace de red tiene su propia lista de interfaces, direcciones, rutas, firewall y sockets. Los procesos siguen compartiendo kernel y archivos de Kali. Una VM tiene sistema invitado y kernel propios.

### Interfaces veth

El script repite este patrón para WAN-firewall, firewall-DMZ y firewall-LAN:

```bash
ip link add wan-a type veth peer name fw-wan
ip link set wan-a netns cowrie-wan
ip link set fw-wan netns cowrie-fw
```

**ip link add** crea dos interfaces veth conectadas como un cable virtual: los paquetes que salen por un extremo aparecen en el otro. **ip link set ... netns ...** mueve cada extremo al namespace indicado.

**ip netns add cowrie-wan** crea el espacio nombrado. **ip netns list** enumera los existentes. Antes de crear nada, el script busca los cuatro nombres previstos; si alguno ya está, se detiene. No borra ni reemplaza una corrida anterior.

### Direcciones y rutas

Por ejemplo:

```bash
ip -n cowrie-wan addr add 192.168.10.50/24 dev wan-a
ip -n cowrie-wan link set wan-a name eth0
ip -n cowrie-wan link set eth0 up
ip -n cowrie-wan route add default via 192.168.10.2
```

- **ip -n cowrie-wan:** ejecuta dentro de ese namespace.
- **addr add:** asigna dirección y prefijo a la interfaz.
- **/24:** equivale a la máscara 255.255.255.0.
- **dev:** indica la interfaz que se modifica.
- **name eth0:** renombra la interfaz dentro de ese espacio.
- **up:** activa la interfaz.
- **route add default via ...:** agrega la ruta para destinos sin una ruta más específica.

La ruta WAN termina en 192.168.10.2, dirección del firewall del laboratorio. No apunta al router doméstico ni a Internet. El Kali anfitrión se comprueba aparte y debe carecer de ruta por defecto.

El firewall recibe 192.168.10.2/24, 10.10.20.1/24 y 10.10.30.1/24. DMZ usa 10.10.20.10/24; LAN empieza con 10.10.30.20/24. El script opcional agrega 10.10.30.30/24 como alias para HTTPS y SFTP.

**ip -n NAME link set lo up** activa loopback. **ip netns exec cowrie-fw sysctl -w net.ipv4.ip_forward=1** activa el reenvío IPv4 dentro del firewall. Sin esa opción, las reglas forward no bastarían para mover paquetes entre interfaces.

**ip route get DESTINO** consulta qué ruta elegiría el kernel. No envía una prueba de aplicación: muestra interfaz y siguiente salto previstos.

## nftables: leer las reglas

El script carga las reglas con **ip netns exec cowrie-fw nft -f -**. La opción f con guion indica que nft lee desde la entrada estándar; el heredoc marcado NFT contiene ese archivo. Como se ejecuta en cowrie-fw, el cambio queda en ese namespace.

La cadena input:

```nft
table inet lab_filter {
  chain input {
    type filter hook input priority filter; policy drop;
    iifname "lo" accept
    ct state established,related accept
    iifname "fw-wan" udp dport 1194 counter accept
  }
}
```

- **table inet:** permite filtros de IPv4 e IPv6.
- **chain input:** procesa paquetes dirigidos a procesos del firewall.
- **hook input:** conecta la cadena con el recorrido de paquetes del kernel.
- **priority filter:** coloca la cadena en la prioridad habitual de filtrado.
- **policy drop:** descarta al final paquetes que no coinciden con una regla permisiva.
- **iifname "lo" accept:** permite tráfico que entra por loopback.
- **ct state established,related accept:** permite paquetes que conntrack reconoce como parte de una conexión establecida o relacionada.
- **iifname "fw-wan" udp dport 1194:** permite UDP 1194 que entra por WAN; ahí escucha OpenVPN.

La cadena forward decide qué puede cruzar entre interfaces:

```nft
chain forward {
  type filter hook forward priority filter; policy drop;
  ct state established,related counter accept
  iifname "fw-wan" oifname "fw-dmz" ip daddr 10.10.20.10 tcp dport 2222 counter accept
  iifname "fw-dmz" oifname "fw-lan" ip saddr 10.10.20.10 ip daddr 10.10.30.20 tcp dport 514 counter accept
  iifname "fw-lan" oifname "fw-dmz" ip saddr 10.10.30.20 ip daddr 10.10.20.10 tcp dport 2200 counter accept
  iifname "tun0" oifname "fw-lan" ip daddr 10.10.30.30 tcp dport { 22, 443 } counter accept
  iifname "fw-dmz" oifname "fw-lan" counter drop
}
```

- **hook forward:** procesa paquetes que Linux enruta a otra interfaz.
- **iifname/oifname:** comparan interfaz de entrada/salida.
- **ip saddr/ip daddr:** comparan dirección IPv4 de origen/destino.
- **tcp dport:** compara el puerto TCP destino.
- La primera regla de estado permite respuestas de conexiones aceptadas.
- WAN llega a Cowrie si, después de DNAT, el destino es 10.10.20.10:2222.
- DMZ envía registros a 10.10.30.20:514; la regla exige 10.10.20.10 como origen.
- LAN puede llegar al SSH admin 10.10.20.10:2200 desde 10.10.30.20.
- tun0 puede llegar a 10.10.30.30 en TCP 22 y 443. Las llaves forman una lista de puertos.
- La última regla descarta los demás flujos DMZ>LAN. Rsyslog ya pasó por una regla anterior.
- **counter** cuenta paquetes y bytes coincidentes; no genera alertas ni permite tráfico por sí solo.
- **comment** añade una etiqueta legible al ruleset.

La cadena output permite paquetes creados por el firewall. Eso no abre ruta a Internet: la topología no conecta NIC externa y Kali carece de ruta IPv4 por defecto.

La traducción de destino está en otra tabla:

```nft
table ip lab_nat {
  chain prerouting {
    type nat hook prerouting priority dstnat; policy accept;
    iifname "fw-wan" ip daddr 192.168.10.2 tcp dport 22 counter dnat to 10.10.20.10:2222
  }
}
```

**prerouting** ve el paquete antes de elegir su ruta. **dstnat** indica la etapa que traduce el destino. La regla cambia 192.168.10.2:22 por 10.10.20.10:2222. Después forward decide si cruza a DMZ. NAT cambia dirección o puerto; el filtro autoriza o descarta el paso.

**nft list ruleset** muestra las reglas activas. El script guarda un snapshot inicial y otro posterior.

### Comandos de inspección que aparecen en la evidencia

| Comando | Qué muestra | Qué no demuestra por sí solo |
|---|---|---|
| **ip netns list** | Los namespaces nombrados que existen. | Que sus interfaces o rutas estén bien configuradas. |
| **ip -n NOMBRE -brief addr** | Interfaces y direcciones del namespace. | Que los servicios acepten conexiones. |
| **ip -n NOMBRE route** | Rutas disponibles dentro de ese espacio. | Que el siguiente salto responda. |
| **ip route get DESTINO** | Interfaz y siguiente salto que elegiría el kernel. | Que se haya enviado tráfico. |
| **ss -lntp** | Sockets TCP en escucha y proceso asociado. | Que el firewall deje llegar desde otra red. |
| **ss -lunp** | Sockets UDP en escucha y proceso asociado. | Que clientes puedan autenticarse. |
| **nft list ruleset** | Reglas activas en el namespace donde se ejecuta. | Que todas las reglas hayan sido probadas. |
| **cat archivo** | Contenido guardado de un archivo. | Que ese archivo se haya actualizado durante la presentación. |

La demo añade `set -x` antes de cada consulta para imprimir el comando que va a ejecutar; luego espera unos segundos para que se pueda leer la salida. Sus órdenes son consultas de solo lectura a namespaces y archivos QA6.

### Recorrido de la conexión al señuelo

1. cowrie-wan intenta 192.168.10.2:22.
2. El paquete entra por fw-wan; prerouting cambia el destino a 10.10.20.10:2222.
3. El kernel elige la ruta hacia DMZ.
4. forward permite el paquete porque interfaz, IP y puerto coinciden.
5. Conntrack reconoce la respuesta y established,related deja que regrese.
6. Cowrie presenta su shell emulada; no abre una terminal real de Kali.

## Suricata: reglas y alertas

Las dos reglas locales:

```text
alert tcp 192.168.10.0/24 any -> 192.168.10.2 22 (msg:"COWRIE_LAB inbound SSH SYN"; flags:S; sid:2026120201; rev:1;)
alert tcp 192.168.10.0/24 any -> 192.168.10.2 22 (msg:"COWRIE_LAB SSH session"; flow:to_server,established; sid:2026120202; rev:1;)
```

- **alert tcp:** genera alerta si coincide el paquete TCP.
- **192.168.10.0/24 any:** compara origen de esa red y cualquier puerto de origen.
- **-> 192.168.10.2 22:** observa TCP 22 del firewall como destino.
- **msg:** nombre legible de la firma.
- **flags:S:** busca SYN, usado normalmente para iniciar TCP.
- **flow:to_server,established:** selecciona tráfico hacia servidor en una conexión establecida.
- **sid:** identificador de la firma.
- **rev:** revisión de la regla.

El comando de validación usa **suricata -T**; **-c** indica el YAML; **-i fw-wan** la interfaz; **-S local.rules** el archivo de firmas; **-l** la carpeta de registros. La opción **-S carga exclusivamente ese archivo** y deja fuera las firmas indicadas en el YAML. QA6 midió las dos reglas locales, no la cobertura de una base general.

El arranque añade **-D** para dejar Suricata en segundo plano y **--pidfile** para guardar el PID. **sleep 2** espera a que arranque. **kill -0 PID** verifica si existe el proceso; no lo detiene.

Una conexión puede coincidir con varias firmas o producir varias alertas. Las 61 alertas de QA6 son coincidencias, no 61 ataques independientes.

## Cowrie: usuario, contraseña y configuración

**umask 077** hace que archivos nuevos queden accesibles solo al dueño, salvo que el programa cambie los permisos. **openssl rand -hex 12** genera 12 bytes aleatorios y los representa como 24 caracteres hexadecimales. El script guarda ese valor como contraseña ficticia bajo private/.

El usuario se escribe en userdb.txt con formato demo:x:CONTRASEÑA. El diccionario de Hydra contiene dos valores: uno incorrecto y el generado por OpenSSL. No se usa una cuenta externa.

Un bloque Python modifica cowrie.cfg. Recibe la ruta de la configuración y la del log JSON. Busca las secciones [honeypot], [ssh] y [output_jsonlog], sustituye una opción por sección y exige una coincidencia única. Si falta una sección u opción, se detiene antes de guardar parcialmente.

Configura:

- **hostname = srv-contabilidad:** nombre que responde la shell emulada.
- **listen_endpoints = tcp:2222:interface=0.0.0.0:** escucha SSH en TCP 2222 dentro de DMZ.
- **enabled = true:** habilita el registro JSON.
- **logfile = .../cowrie.json:** fija la ruta del registro.

**pgrep -u kali -f ...** busca un proceso Cowrie del usuario kali. Si lo encuentra, intenta detenerlo con cowrie stop. **runuser -u kali** inicia Cowrie como ese usuario dentro de cowrie-dmz. **sleep 3** espera a que abra el puerto. **ss -lntp** lista sockets TCP en escucha, con números y proceso; grep limita la salida a 2222.

## rsyslog: leer, enviar y recibir

El emisor usa **imfile** para leer cowrie.json. **Tag** identifica el origen; **Facility="local6"** clasifica el mensaje; **Severity="info"** asigna prioridad informativa. **PersistStateInterval="1"** solicita guardar estado después de cada línea. **freshStartTail="on"** hace que, en el primer arranque sin estado, empiece al final del archivo y lea eventos nuevos.

**omfwd** reenvía mensajes a 10.10.30.20:514 por TCP. **TCP_Framing="octet-counted"** agrega longitud para separar registros del flujo. **queue.type="LinkedList"** crea una cola; **action.resumeRetryCount="-1"** reintenta sin límite configurado.

El receptor usa **imtcp** para escuchar TCP 514 en 10.10.30.20. Si facility es local6, **omfile** agrega el evento a central-cowrie.log; **stop** deja de evaluar reglas siguientes para ese mensaje.

**rsyslogd -N1 -f ARCHIVO** valida configuración; no prueba conexión. **rsyslogd -n** permanece en primer plano, por eso Bash lo lanza con &. **-i** indica dónde guardar el PID.

El envío QA6 usa TCP plano dentro de la red aislada. TCP no cifra contenido. La documentación recomienda TLS sobre TCP cuando la red no es confiable; TLS no está configurado aquí.

## OpenSSL: CA y certificados

OpenSSL prepara una CA privada, una solicitud de certificado (CSR) y certificados firmados para HTTPS y OpenVPN. El CSR contiene clave pública y datos para el firmante; no contiene la clave privada.

**openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 30** crea una clave RSA de 2048 bits y un certificado autofirmado para la CA. **-nodes** deja la clave sin frase de contraseña; permisos y almacenamiento privado la protegen en la demo. **-subj** define el nombre; **-addext** agrega extensiones X.509; **CA:TRUE** permite usar el certificado para firmar.

**openssl req -new -newkey rsa:2048 ... -keyout ... -out ...csr** crea una clave y un CSR. Las extensiones HTTPS incluyen:

- **CA:FALSE:** el certificado final no firma otros certificados.
- **extendedKeyUsage=serverAuth:** indica uso de servidor.
- **subjectAltName=IP:10.10.30.30,DNS:lab.local:** nombres que el cliente puede comprobar.

**openssl x509 -req -in CSR -CA ca.crt -CAkey ca.key -CAcreateserial ... -extfile EXTENSIONES** firma el CSR. El script repite el proceso para certificados del servidor y cliente OpenVPN.

**openssl verify -CAfile ca.crt certs...** comprueba la cadena con esa CA. **openssl x509 -noout -subject -issuer -dates -ext subjectAltName** imprime campos; mostrarlos no sustituye la verificación.

## OpenVPN: directivas

En el servidor:

| Directiva | Qué configura |
|---|---|
| local 192.168.10.2 | Dirección WAN del firewall a la que se enlaza. |
| port 1194, proto udp4 | UDP sobre IPv4 en puerto 1194. |
| dev tun0 | Interfaz virtual de túnel IP de capa 3. |
| topology subnet | Asigna direcciones del túnel como subred. |
| server 10.8.0.0 255.255.255.0 | Rango virtual para clientes. |
| push "route 10.10.30.0 255.255.255.0" | Informa que LAN se alcanza por el túnel. |
| ca, cert, key | CA, certificado de servidor y clave privada. |
| dh none | No carga parámetros Diffie-Hellman estáticos separados. |
| tls-auth ta.key 0 | Añade clave HMAC al canal; 0 marca sentido del servidor. |
| keepalive 10 60 | Envía señales periódicas y fija el umbral configurado. |
| persist-key, persist-tun | Conservan clave y túnel durante ciertos reinicios. |
| verb 3 | Ajusta el detalle de mensajes. |
| status ARCHIVO 5 | Guarda estado y lo actualiza cada cinco segundos. |

En el cliente, **client** activa modo cliente; **remote 192.168.10.2 1194** define servidor; **nobind** deja elegir el puerto local; **remote-cert-tls server** verifica el rol del certificado; **tls-auth ... 1** usa el sentido opuesto al servidor; **route ...** agrega la ruta LAN por tun0.

**openvpn --genkey secret ta.key** crea la clave HMAC compartida de tls-auth. Es distinta de las claves privadas de certificado. El firewall permite UDP 1194 hacia sí mismo; la cadena de reenvío decide a qué servicios llega el cliente.

El test inicia OpenVPN en segundo plano con **--daemon**, escribe PID con **--writepid** y agrega mensajes mediante **--log-append**. **ip route get 10.10.30.30** confirma que la ruta usa tun0; falta comprobar que el servicio responda.

La configuración no contiene directivas user o group para bajar privilegios de OpenVPN. Para un servicio permanente hay que revisar privilegios y aislar el proceso en una VM.

## OpenSSH: administración y SFTP

### Claves de cliente y servidor

**ssh-keygen -q -t ed25519 -N '' -f RUTA** genera un par Ed25519. **-q** reduce mensajes; **-t** indica tipo; **-N ''** deja la privada sin frase de paso para automatizar esta práctica; **-f** define los archivos de salida.

**authorized_keys** contiene la clave pública del cliente que el servidor permite. **known_hosts** contiene la clave pública del servidor que el cliente espera. Cumplen funciones distintas.

**chmod 700 private/** limita el acceso al directorio a su dueño. **chmod 600 ARCHIVO** limita lectura y escritura; **chmod 644 CERTIFICADO** permite leer el certificado público. **chown kali:kali** cambia dueño y grupo; la opción **-R** aplica el cambio de forma recursiva a lo que contiene el directorio.

La prueba Paramiko de Cowrie usa **AutoAddPolicy**, que confía automáticamente en una host key desconocida. Simplifica la demo, pero no comprueba la identidad del señuelo. La prueba SSH admin usa **StrictHostKeyChecking=yes** y un archivo de host keys específico.

### SSH admin en TCP 2200

El servidor escucha en 10.10.20.10:2200, permite al usuario kali y exige clave pública. **PasswordAuthentication no** y **KbdInteractiveAuthentication no** desactivan contraseña e interacción; **AuthenticationMethods publickey** requiere clave; **PermitRootLogin no** impide root.

**AllowTcpForwarding no**, **AllowAgentForwarding no**, **X11Forwarding no**, **PermitTunnel no** y **PermitTTY no** desactivan reenvío TCP, agente, X11, túnel IP y terminal interactiva. **MaxAuthTries 2** limita intentos; **LogLevel VERBOSE** amplía el registro. **sshd -t -f ARCHIVO** valida sintaxis sin iniciar servicio.

La prueba usa **ssh -T** para no pedir terminal; **-p 2200** para el puerto; **-i** para la clave; **BatchMode=yes** para no pedir interacción. **StrictHostKeyChecking=yes** obliga a comparar la host key; **UserKnownHostsFile=...** indica la lista confiable; **GlobalKnownHostsFile=/dev/null** evita otra lista global. La orden remota escribe un marcador y ejecuta **id -un**; el script exige ambas líneas exactas.

### SFTP y túnel local

El servidor LAN escucha en 10.10.30.30:22, acepta claves y define **Subsystem sftp internal-sftp**. **AllowTcpForwarding local** permite túneles locales iniciados por cliente. **PermitOpen 10.10.30.30:443** limita destino. **StrictModes yes** hace que OpenSSH revise permisos.

El archivo no incluye **ForceCommand internal-sftp** ni **ChrootDirectory**. El código prueba transferencia y reenvío restringido; no demuestra que la cuenta esté confinada a SFTP o a un directorio.

```bash
ssh -p 22 -f -M -N -S "$SSH_TUNNEL_CONTROL" \
  -o ControlPersist=2m -o BatchMode=yes -o ExitOnForwardFailure=yes \
  -L 127.0.0.1:8443:10.10.30.30:443 kali@10.10.30.30
```

- **-p 22:** conecta al SSH de LAN.
- **-f:** pasa a segundo plano después de autenticarse.
- **-M:** crea un proceso maestro controlable.
- **-N:** no ejecuta una orden remota; mantiene el túnel.
- **-S SOCKET:** guarda el control en un socket Unix.
- **ControlPersist=2m:** mantiene el maestro durante el intervalo configurado.
- **BatchMode=yes:** no pregunta contraseñas.
- **ExitOnForwardFailure=yes:** falla si no abre el reenvío.
- **-L 127.0.0.1:8443:10.10.30.30:443:** escucha en localhost:8443 y envía la conexión a HTTPS desde el servidor SSH.

El test espera que **ss -lnt** muestre 127.0.0.1:8443. Luego **curl --connect-to** manda HTTPS por ese puerto y conserva lab.local como nombre del certificado. **PermitOpen** sigue limitando el destino.

La función stop_ssh_tunnel manda **ssh -O exit** al proceso maestro. **trap ... EXIT** ejecuta esa limpieza al salir, incluso si falla una prueba.

## HTTPS: servidor y validación

El servidor Python abre 10.10.30.30:443. **ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)** crea contexto TLS; **load_cert_chain** carga certificado y clave; **wrap_socket(..., server_side=True)** agrega TLS al socket. El manejador contesta GET con texto fijo y registra la IP del cliente.

La prueba:

```bash
curl --noproxy '*' --cacert "$LAB/public/ca.crt" \
  --resolve lab.local:443:10.10.30.30 --fail --silent --show-error \
  https://lab.local/
```

- **--noproxy '*':** evita el proxy HTTP del entorno.
- **--cacert:** usa la CA del laboratorio para validar la firma.
- **--resolve:** dirige ese host y puerto a la IP LAN sin cambiar el nombre HTTPS.
- **--fail:** devuelve error ante estados HTTP 400 o mayores.
- **--silent --show-error:** quita progreso, pero conserva mensajes de error.

La URL sigue usando lab.local, así que TLS comprueba el SAN DNS. El servidor devuelve texto fijo y no implementa autenticación. El script lo inicia como root para abrir TCP 443; hay que revisar esta decisión antes de hacerlo permanente.

## Matriz de integración

### Nmap

```bash
nmap -n -Pn -sS -sV -p 22 192.168.10.2 \
  --reason --max-retries 1 --host-timeout 20s -oN resultado.txt
```

- **-n:** no resuelve DNS inverso.
- **-Pn:** omite descubrimiento de hosts para el destino indicado.
- **-sS:** usa SYN TCP para inferir el estado del puerto.
- **-sV:** intenta identificar servicio y versión.
- **-p 22:** limita la prueba a un puerto.
- **--reason:** muestra qué respuesta justificó el estado.
- **--max-retries 1:** limita reintentos.
- **--host-timeout 20s:** fija límite de tiempo para el host.
- **-oN:** guarda salida legible.

La orden corre dentro de cowrie-wan, por lo que el cliente usa la red privada. Prueba un puerto, no una evaluación amplia.

### Hydra y la shell Cowrie

Hydra usa **-l demo** para el usuario, **-P ARCHIVO** para la lista, **-t 1** para una tarea, **-f** para detenerse al encontrar una coincidencia y **ssh://IP:PUERTO** para protocolo y destino. La lista tiene dos contraseñas ficticias.

El sufijo **|| true** permite leer la salida aunque Hydra termine con código distinto de cero. Python busca la frase de coincidencia y exige exactamente una. Ignorar el código no hace que cualquier resultado pase.

Paramiko abre SSH al señuelo, desactiva el agente, pide una shell, envía ls, whoami, cat /etc/passwd y uname -a, lee las respuestas y guarda la sesión. La función drain acumula bytes durante ventanas cortas. Cowrie responde desde la shell emulada.

**AutoAddPolicy** confía en la clave desconocida del señuelo. El test verifica que hubo sesión y respuestas; no comprueba la identidad del host.

### Conectividad bloqueada o permitida

**nc -z -w 2 HOST PUERTO** intenta abrir TCP sin enviar datos de aplicación. **-z** activa modo de prueba de puertos; **-w 2** limita la espera. El script lo ejecuta desde WAN a TCP 22, 443 y 2200 y desde DMZ a TCP 443 y 22; esas conexiones deben fallar.

Desde DMZ prueba TCP 514 a 10.10.30.20; esa conexión debe funcionar. La salida cruda queda en private/ y el script escribe PASS/FAIL. Un fallo no identifica por sí solo si la causa es firewall, ruta, timeout o servicio apagado. Se interpreta junto con reglas y sockets.

### OpenVPN, SSH admin y HTTPS

El cliente inicia OpenVPN si **pgrep -af** no encuentra el proceso esperado. Un bucle espera hasta 20 segundos a que **ip route get 10.10.30.30** use tun0. Si no ocurre, agrega las últimas 40 líneas del log y falla.

La prueba SSH admin parte de cowrie-lan. **grep -qx** busca una línea exacta: **-q** no imprime coincidencias y **-x** exige que toda la línea coincida. Comprueba marcador y usuario kali.

HTTPS se prueba desde WAN con VPN. La ruta usa el túnel para llegar a LAN; curl valida la CA y el nombre SAN.

### Túnel SSH y SFTP

Si el túnel no inicia, el script filtra errores con **grep -E** y **tail**. **ssh-keygen -lf** muestra el fingerprint esperado. **ssh-keyscan** consulta la clave presentada para ayudar a comparar; no autentica el servidor.

El archivo batch de SFTP usa **put** para subir y **get** para recuperar. **sftp -b** ejecuta esas órdenes; **-i** indica llave; **-P** el puerto; **StrictHostKeyChecking=yes** exige validar host key. **sha256sum** calcula hashes del original y la copia; **cmp -s** compara bytes y falla si difieren. Hashes iguales respaldan igualdad de contenido, no quién creó el archivo.

### Filtrado de registros

El bloque Python de Cowrie carga JSON línea por línea y conserva timestamp, eventid, src_ip, dst_ip, session, username, input y sensor. Para mensajes de rsyslog, quita el prefijo hasta la primera llave antes de interpretar JSON. Descarta líneas inválidas.

El bloque de Suricata conserva objetos con event_type igual a alert y extrae datos de red, firma, identificador y severidad. No contiene todo EVE ni mide por sí solo falsos positivos.

Al final **nft list ruleset** guarda reglas posteriores; **date -u** registra la hora UTC; **chown** devuelve archivos a kali. Los códigos 10-20 identifican fallos de conectividad, túnel, SFTP o evidencia.

## Captura de la consola del video

**capturar-terminal-qa6.ps1** usa VMware vmrun para copiar demo-terminal-qa6.sh a Kali, abrir una consola con openvt y capturar cuadros con captureScreen. El guion ejecuta ip netns list y cat sobre evidencia guardada; no vuelve a correr Nmap, Hydra ni OpenVPN.

La contraseña entra como SecureString, pero se convierte temporalmente a texto para pasarla a vmrun y sudo -S dentro de Kali. Al final el script intenta liberar el BSTR y volver la consola a VT7. Durante la operación puede quedar en memoria o en argumentos de procesos; no debe aparecer en el video ni publicarse.

FFmpeg recibe cuadros PNG numerados. **-r** fija cuadros por segundo; **-i** elige la secuencia; **-c:v libx264** usa H.264; **-preset ultrafast** prioriza velocidad; **-crf 22** ajusta calidad y tamaño; **-pix_fmt yuv420p** mejora compatibilidad; **-movflags +faststart** facilita reproducción web.

El capturador descarta el primer cuadro que supera 150 KB y corta la toma; usa ese tamaño como señal de que la consola salió del modo de texto. Es una heurística basada en el peso del PNG, no en reconocer qué ventana aparece.

**generar-video-demo.ps1** lee video/demo-qa6.json, usa Microsoft Raul, crea subtítulos VTT y portada y une voz con cuadros. **generar-narracion.ps1** es otra ruta: usa Microsoft Sabina Desktop y crea un WAV para otro demo HTML. Ese WAV no es el audio del MP4 publicado.

## Conceptos que conectan las pruebas

- **Ruta:** siguiente salto que escoge el kernel.
- **NAT:** traducción de dirección o puerto; no es autorización.
- **Conntrack:** sigue flujos para reconocer respuestas autorizadas.
- **ACL:** regla que filtra por origen, destino, interfaz, protocolo o puerto.
- **TUN:** interfaz virtual que transporta paquetes IP de una VPN.
- **CA y SAN:** la CA firma certificados; SAN enumera nombres o IP que se comparan con el destino.
- **Host key:** identifica al servidor SSH. La clave del usuario se autoriza aparte.
- **SFTP:** transferencia de archivos dentro de SSH; no es FTP tradicional.
- **IDS e IPS:** IDS observa y alerta; IPS puede bloquear en línea. Suricata se usó como IDS.
- **Syslog TCP:** transporta mensajes, pero sin TLS el contenido no está cifrado.
- **SHA-256:** resume bytes; hashes iguales respaldan igualdad del archivo, no su procedencia.
- **Namespace y VM:** un namespace separa red y comparte kernel; una VM tiene kernel invitado.

## Preguntas técnicas difíciles

### ¿Qué diferencia hay entre ruta, DNAT y filtrado?

La ruta decide por dónde sale un paquete. DNAT cambia dirección o puerto destino. La regla forward acepta o descarta el cruce. En QA6 192.168.10.2:22 se traduce a 10.10.20.10:2222; después el filtro permite ese flujo concreto.

### ¿Qué significa established,related?

Conntrack recuerda el estado de la conexión. La regla permite respuestas de flujos autorizados y paquetes relacionados; no abre todos los puertos para conexiones nuevas.

### ¿Por qué hay tablas inet e ip?

inet permite cadenas IPv4 e IPv6. La tabla NAT declarada como ip corresponde a IPv4. La corrida usa direcciones y rutas IPv4.

### ¿Suricata bloqueó Nmap o Hydra?

No. Suricata observa y genera alertas; no se configuró inline ni conectado a nftables. El filtrado lo hacen las reglas de nftables.

### ¿Por qué hay 61 alertas?

Una conexión puede coincidir con varias firmas o generar varias alertas en distintos paquetes. El número cuenta eventos de las firmas locales, no ataques independientes.

### ¿Qué implica -S en Suricata?

Carga solo las firmas del archivo indicado y deja fuera las del YAML. QA6 probó las dos firmas locales, no una base completa.

### ¿Una ruta por tun0 prueba que la VPN funciona?

Muestra qué interfaz elegiría el kernel. También hacen falta OpenVPN activo, ACL que permita el flujo y una aplicación que responda.

### ¿Por qué probar bloqueos primero sin VPN?

Se comprueba que WAN no alcance SFTP, HTTPS ni SSH admin directamente. Después se prueba el acceso por VPN y el límite de puertos.

### ¿Un rechazo de nc identifica la regla que bloqueó?

No. Puede deberse a firewall, ruta, servicio apagado o timeout. Se interpreta junto con el ruleset y los sockets en escucha.

### ¿StrictHostKeyChecking=yes autentica al usuario?

Verifica la clave del servidor. La autenticación del cliente ocurre aparte con su clave privada y la clave pública autorizada.

### ¿Qué demuestra el certificado HTTPS?

Que se validaron la cadena firmada por la CA del laboratorio y el nombre SAN. No es una CA pública ni demuestra que la aplicación sea segura.

### ¿tls-auth es el certificado VPN?

No. El certificado identifica cliente y servidor dentro de TLS. tls-auth agrega una clave HMAC al canal de control; 0 y 1 indican sentidos distintos.

### ¿TCP 514 cifra eventos?

No. TCP transporta el flujo y octet-counted separa mensajes, pero el montaje no usa TLS.

### ¿SHA-256 demuestra autenticidad?

Demuestra que los bytes comparados coinciden si los hashes coinciden. Sin firma o hash de fuente confiable, no prueba quién creó el archivo.

### ¿Por qué Cowrie corre como usuario kali?

Reduce privilegios del proceso que recibe sesiones. Los scripts de red requieren root para crear interfaces y reglas.

### ¿El servidor Python HTTPS está listo para producción?

No. Devuelve texto fijo, no implementa autenticación y se inicia como root para abrir TCP 443. Sirve para probar ruta, TLS y SAN.

### ¿La configuración llamada SFTP impide usar una shell?

No está demostrado. Define SFTP y permite reenvío local limitado, pero no incluye ForceCommand internal-sftp ni ChrootDirectory.

### ¿Qué falta para probar cinco VMs?

Crear las máquinas, asignar NICs a segmentos, configurar pfSense u OPNsense, separar Cowrie y rsyslog en hosts y repetir la matriz.

## Referencias técnicas

- [Manual de nftables](https://netfilter.org/projects/nftables/manpage.html) y [cadenas y hooks](https://wiki.nftables.org/wiki-nftables/index.php/Configuring_chains).
- [Manual ip-netns](https://man7.org/linux/man-pages/man8/ip-netns.8.html), [ip-link](https://man7.org/linux/man-pages/man8/ip-link.8.html) y [veth](https://man7.org/linux/man-pages/man4/veth.4.html).
- [Opciones de Suricata 8.0.6](https://docs.suricata.io/en/suricata-8.0.6/command-line-options.html).
- [Manual OpenVPN 2.6](https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual.html) y [recomendaciones de seguridad](https://openvpn.net/community-docs/hardening-openvpn-security/).
- [Rsyslog imfile](https://docs.rsyslog.com/doc/configuration/modules/imfile.html), [imtcp](https://docs.rsyslog.com/doc/configuration/modules/imtcp.html) y [omfwd](https://docs.rsyslog.com/doc/configuration/modules/omfwd.html).
- [Manual sshd_config](https://man.openbsd.org/sshd_config), [OpenSSL req](https://docs.openssl.org/4.0/man1/openssl-req/) y [escaneos Nmap](https://nmap.org/book/man-port-scanning-techniques.html).
- [Manual de THC Hydra](https://github.com/vanhauser-thc/thc-hydra/blob/master/hydra.1).
