# Presentación del laboratorio Cowrie

## 1. El señuelo

Montamos un señuelo SSH en una red de pruebas. La idea era ver a dónde llegaba una conexión desde WAN, qué registraba Cowrie y desde dónde podíamos entrar a los servicios internos.

## 2. La propuesta de cinco máquinas

En el diseño, Kali genera el tráfico de prueba. El firewall concentra OpenVPN y Suricata. Cowrie va en la DMZ y, dentro de la LAN, dejamos los servicios y los registros en máquinas distintas. Ese despliegue queda pendiente.

## 3. Cómo hicimos la prueba

Usamos una sola máquina virtual con Kali. Los cuatro espacios de red nos dejaron probar el tráfico como si viniera de zonas distintas. Todos compartían el kernel y el sistema de archivos de Kali.

## 4. Dos accesos SSH

Cuando llegó una conexión al puerto 22 desde WAN, el firewall la mandó al señuelo. Para administrar la DMZ usamos otro puerto, el 2200. Pudimos entrar por ahí desde LAN con una clave y comprobar la identidad del servidor. Desde WAN quedó bloqueado.

## 5. Qué quedó registrado

Cowrie guardó los intentos de inicio de sesión y respondió con una consola emulada. Suricata activó sus reglas locales durante la prueba. Una misma conexión puede disparar varias alertas. Para comprobar que el colector recibió los registros de Cowrie, comparamos los archivos filtrados. Coincidieron byte por byte.

## 6. Acceso por OpenVPN

Primero probamos llegar a la LAN desde fuera, sin VPN. El firewall bloqueó el acceso. Con OpenVPN pudimos llegar a HTTPS y comprobar el certificado con nuestra CA. También recuperamos un archivo por SFTP y comparamos su SHA-256 con el del original.

## 7. Qué queda por probar

En esta prueba, el colector y los servicios de la LAN compartían un espacio de red. Con dos servidores separados podríamos comprobar si los registros siguen llegando cuando el firewall aplica reglas entre equipos.

## 8. Cómo comprobar los resultados

El archivo de nftables guarda las reglas y sus contadores después de la prueba. Los registros permiten revisar qué vio Cowrie y qué recibió el colector. En el informe están las rutas a esos archivos.

## 9. Demo

En la demo podemos seguir el recorrido de la conexión, ver los registros y abrir el informe. El video de QA6 dura 2:46 y muestra una recreación de la terminal con narración sintética y subtítulos. Para revisar la administración por el puerto 2200, abro los resultados del 8 de diciembre.

[Abrir demo](https://raulivan1200.github.io/cowrie-proyecto-final/demo/)

## Detalles para las preguntas

**¿Por qué cinco máquinas?** Para poner el señuelo en su propia zona y guardar los registros en un servidor separado de los servicios.

**¿Cuántas alertas registró Suricata?** En QA6, Suricata registró 61 alertas de firmas locales.

**¿Qué tendría que hacer para comprobar la propuesta?** Montar las cinco máquinas y repetir las pruebas de acceso, bloqueo y envío de registros entre ellas.
