# Registro de decisiones

Cada decisión con el problema que la provocó, lo que se eligió, lo que se
descartó y por qué. **Las decisiones no se borran ni se reescriben**: si una se
cambia, se añade otra abajo que la sustituye y se dice cuál era.

Las que llevan fecha es porque se midió algo ese día. Las demás se tomaron
construyendo el proyecto, entre octubre y noviembre de 2026.

---

## El proyecto entero

### 1. Se guardan las órdenes, no sólo la configuración

**El problema.** Guardando los ficheros de configuración, al reconstruir la
máquina falta la mitad del estado: el paquete instalado, el servicio habilitado,
el certificado, los dueños de las carpetas. Nada de eso está escrito en la
configuración de Apache.

**Lo que se hizo.** Un guion que produce ese estado, guardado junto a la
configuración.

**Lo que se descartó.** Un documento con la lista de órdenes a ejecutar. Se
descartó porque un documento no se puede ejecutar ni comprobar, y porque nadie
lo mantiene al día.

### 2. Se puede volver a pasar sin romper nada

**El problema.** Un guion de puesta en marcha que sólo se puede ejecutar una vez
no sirve de red de seguridad, que es justo para lo que está.

**Lo que se hizo.** Cada paso comprueba si ya está hecho y lo dice. Pasarlo dos
veces sobre un nodo preparado no cambia nada y no da ningún error.

**El coste, aceptado.** Cada función es más larga de lo que sería sin eso, y
varias tienen un `if` cuya única razón de ser es la segunda pasada.

### 3. Intérprete de órdenes, no un gestor de configuración

**El problema.** Esto es exactamente lo que resuelven las herramientas de
gestión de configuración, y mejor.

**Lo que se hizo.** Dejarlo en bash y en órdenes del sistema.

**Por qué.** Con un gestor de configuración, lo que se aprende y lo que se lee
es la herramienta. Aquí importa ver qué hace cada orden sobre el sistema. Y esto
corre con lo que cualquier Linux ya tiene puesto.

**Dónde deja de valer esta decisión**, que conviene decirlo: en cuanto haya que
mantener más de unas pocas máquinas. Entonces lo correcto es el gestor.

### 4. Repartido en diez módulos — 06/11/2026

**El problema.** Un solo fichero de 641 líneas, en el que no se encuentra lo que
se busca. Y algo medible: la función que escribe los avisos estaba **copiada
cuatro veces**, una en cada guion del proyecto.

**Lo que se hizo.** Diez módulos en `biblioteca/`, uno por ámbito, y un punto de
entrada que sólo los carga y ordena los pasos: 40 líneas de código.

**Lo que se descartó.** Prefijos de espacio de nombres en las funciones, al
estilo `configuracion::instala`. Bash los admite, pero con una veintena de
funciones de nombre ya descriptivo no aportan y restan legibilidad.

**El coste, aceptado.** Deja de ser un fichero suelto que se copia y se ejecuta.
No estorba porque el guion de réplica ya copiaba carpetas enteras.

### 5. Los avisos admiten dos salidas — 06/11/2026

**El problema.** Al juntar las cuatro copias de la función de avisos se vio que
**no eran iguales**: tres escribían en la salida normal y una en la de errores,
a propósito, porque su salida normal es el resultado que se encauza a un
fichero.

**Lo que se hizo.** El módulo respeta una variable que dice por dónde salen los
avisos, y el guion que compara módulos la pone a la salida de errores antes de
cargarlo.

**Lo que se descartó.** Unificarlas en la salida normal, que era lo cómodo:
habría roto el único de los cuatro guiones que lo tenía bien pensado.

### 6. El módulo de las extensiones no se llama «módulos» — 06/11/2026

**El problema.** Los ficheros de `biblioteca/` son módulos del proyecto, y lo
que gestiona uno de ellos son módulos de Apache. Dos cosas distintas con el
mismo nombre en la misma carpeta.

**Lo que se hizo.** El fichero se llama `extensiones.sh`, y en los mensajes se
les sigue llamando módulos, que es como los nombra Apache.

---

## La máquina

### 7. La distribución se averigua por el gestor de paquetes

**El problema.** Las rutas de Apache cambian con la distribución, y un guion
atado a la suya sirve donde se escribió y en ningún otro sitio.

**Lo que se hizo.** Se pregunta si existe `apt-get` o `dnf`.

**Lo que se descartó, y es el detalle que importa.** Mirar si existe
`/etc/apache2` o `/etc/httpd`, que parece equivalente. No lo es: esa carpeta la
crea el paquete, así que en un nodo recién montado —el estado en el que está la
primera vez que se pasa el guion— no existe ninguna de las dos, y el guion
abortaría antes de llegar a instalar Apache, que es una de las cosas que hace.
El gestor de paquetes está en la máquina desde que se instaló el sistema.

### 8. No se fija la versión de Apache

**El problema.** La versión de la distribución va por detrás de la que publica
el proyecto Apache.

**Lo que se hizo.** Se instala la que trae la distribución, y el número se anota
en `observaciones/version-anotada.txt` para compararlo.

**Por qué.** La distribución congela una versión, la prueba con el resto del
sistema y le aplica las correcciones de seguridad sin cambiarle el número. Va
por detrás **sin estar desactualizada**. Lo que deja desactualizada una máquina
es no actualizarla, que es otra cosa.

### 9. Las carpetas de trabajo van colgadas del nombre del nodo

**El problema.** Una de las vías de montar el laboratorio es tener los dos nodos
en la misma máquina.

**Lo que se hizo.** `/opt/laboratorio/<nodo>/`.

**Por qué.** Con una ruta fija, esa vía dejaría a los dos nodos compartiendo
carpeta sin que nadie se enterara.

### 10. El fichero de equivalencias del sistema no se escribe

**El problema.** El laboratorio necesita que los nombres se resuelvan, y eso se
escribe en un fichero del sistema.

**Lo que se hizo.** El proyecto **recuerda** lo que hay que escribir y lo
escribe la persona.

**Por qué.** Ese fichero es de la máquina, no del proyecto, y un guion que lo
modifique por su cuenta puede romper la red de quien lo ejecuta.

---

## La configuración

### 11. Lo propio va en un fichero propio

**El problema.** Lo cómodo es editar el fichero principal de la distribución.

**Lo que se hizo.** Un fichero propio en la carpeta de disponibles, activado con
la orden de la distribución, que crea el enlace en la de activos. El fichero
principal queda exactamente como vino del paquete.

**Qué se gana.** Se puede comparar lo que hay con lo que vino, y retirar lo
propio es una orden.

### 12. La configuración de seguridad de la distribución se desactiva

**El problema, medido.** La carpeta de configuraciones activas **se lee por
orden alfabético**, así que `security.conf` va después de `intranet.conf` y pisa
lo que éste escriba sobre lo mismo. Medido: con `security.conf` activado,
`ServerTokens Prod` escrito en la configuración del proyecto **no cambia la
cabecera**. Una medida de seguridad escrita en el sitio equivocado no es media
medida: es ninguna.

**Lo que se hizo.** Se desactiva, y sus **tres** decisiones se reescriben en la
configuración propia.

**Por qué tres y no dos.** Sólo queríamos cambiar dos. La tercera era una
protección que ya estaba puesta y que se habría perdido por descuido.

**Lo que se descartó.** Borrar el fichero. Desactivado se puede volver a activar
con una orden, que es para lo que existe el par de carpetas.

### 13. Los ficheros de sitio se copian, no se enlazan

**Lo que se hizo.** El guion copia los ficheros a la carpeta de la máquina.

**Por qué.** Lo que el servidor lee es la copia, así que se puede comparar con
el original del proyecto y ver si alguien la cambió a mano.

### 14. El número del nombre del fichero es parte del contenido

**El problema.** La carpeta de sitios activos se lee por orden alfabético, y el
primero que el servidor lee es el que se queda el papel de sitio por omisión.

**Lo que se hizo.** El sitio por omisión del proyecto empieza por `000`, y el de
la distribución se retira. Mientras ese esté activo, el del proyecto no manda:
quien entre por la dirección de la máquina se lleva la página de bienvenida de
la distribución. No da ningún error y no lo dice nadie.

---

## La seguridad

### 15. El fichero de claves se crea vacío

**Lo que se hizo.** El guion lo crea vacío, con sus permisos, y las claves se
añaden a mano en la máquina.

**Por qué.** Una contraseña metida en un guion acaba en el repositorio, y una
contraseña que entra una vez en un repositorio está comprometida aunque se borre
después, porque la historia la conserva. **Lo que se versiona es cómo construir
el servidor, no sus secretos.**

**Y va fuera de lo que el servidor publica**: dentro de la carpeta de un sitio se
podría pedir por su dirección, y lo publicado sería la lista de usuarios con sus
contraseñas cifradas.

### 16. Los permisos se comprueban, y hay tres respuestas — 06/11/2026

**El problema.** Si quien atiende peticiones puede escribir la configuración, un
fallo en cualquier cosa que corra como el servidor se convierte en control del
servidor entero. Y es la única medida que, cuando está mal, no da ningún
síntoma: el servidor sirve igual.

**Lo que se hizo.** La búsqueda la ejecuta el propio usuario del servidor, que es
quien tiene que contestar la pregunta, y el guion **se detiene** si encuentra
algo escribible.

**El fallo que esto arrastró, y su corrección.** La búsqueda se lanzaba sin
cambiar de directorio, así que arrancaba donde se hubiera llamado al guion. Si
el usuario del servidor no podía atravesar ese directorio —la carpeta personal
de quien administra, sin ir más lejos— la búsqueda abortaba antes de mirar nada,
el error se perdía, el resultado salía vacío **y la función anunciaba «permisos
correctos» sin haber comprobado ninguno.**

Corregido en dos sitios: la búsqueda se lanza desde la raíz, y ahora hay **tres
respuestas y no dos** —no puede escribir, sí puede, y no he podido
comprobarlo—. Antes la tercera se contaba como la primera, que es la peor manera
de equivocarse en una comprobación de seguridad.

### 17. El certificado se genera en la máquina

**Lo que se hizo.** Se genera allí, se le ponen los permisos y **se comprueba que
se los ha puesto**.

**Por qué tanto cuidado.** Quien tiene la clave privada no es que pueda leer el
tráfico: **puede ser el servidor.**

**Es de laboratorio y el navegador avisa.** En una máquina de verdad se pide a
una autoridad. El aviso no es un fallo del montaje: es la parte que acredita
quién eres haciendo su trabajo.

---

## Los registros y el rendimiento

### 18. La rotación no se monta: se comprueba la que hay

**El problema.** La distribución ya trae la rotación configurada, y montar el
otro mecanismo encima **es peor que no montar ninguno**: uno mueve el fichero
mientras el otro sigue escribiendo en él, el servidor no se entera, no da ningún
error, y las trazas desaparecen en silencio.

**Lo que se hizo.** Comprobar que la pieza que ya hay funciona, decirlo, y
dejarla en paz. Es el único módulo del proyecto cuyo aporte consiste en no hacer
nada.

### 19. Una medición sola no dice nada — 04/11/2026

**El problema, medido.** Tres medidas de la misma orden sobre la misma máquina
sin cambiar nada se separaron un **siete por ciento**. Por debajo de ahí no se
puede afirmar que un cambio haya hecho algo.

**Lo que se hizo.** Las mediciones se repiten antes de concluir, y los números
quedan en `observaciones/mediciones.txt` con la advertencia de que son de esa
máquina y no sirven de objetivo para ninguna otra.

**Y un aviso que cuesta caro olvidar.** Los ajustes del multiproceso **no los
aplica una recarga en caliente**: hace falta reiniciar. Quien no lo sepa medirá
dos veces el mismo servidor y concluirá que el cambio no sirve.

---

## El alcance

### 20. El relevo entre balanceadores queda fuera

**El problema.** El proyecto reparte carga entre dos nodos, pero el que reparte
es uno solo: si cae, cae todo. Resolverlo necesita una pieza que no es Apache.

**Lo que se hizo.** Dejarlo fuera del proyecto, documentado como lo que es: el
siguiente paso, y de otra herramienta.

**Por qué.** Entra una pieza nueva, dos máquinas más y una dirección que salta de
una a otra. Es un proyecto propio, no el final de éste.

---

## Lo que se corrigió después

### 21. La instalación también ramifica por familia — 07/11/2026

**Completa la decisión 7, que se quedó a medias.** El proyecto averiguaba la
distribución por el gestor de paquetes y ajustaba con ella las rutas, los
nombres del paquete y del servicio y lo que hace cada módulo. Todos ramificaban
menos uno: el que instala Apache, que preguntaba e instalaba con las órdenes de
la familia Debian sin mirar en cuál estaba.

**Lo que eso provocaba.** En una máquina de la familia Red Hat el proyecto
reconocía bien la familia, resolvía todas las rutas y se estrellaba en el primer
paso que hace algo, con un «apt-get: orden no encontrada» que no dice nada de la
causa. El resto del proyecto estaba preparado para esa familia y no se llegaba
nunca.

**Lo que se hizo.** Tres cosas, en el módulo del servicio y en el del entorno:

- La pregunta de si el paquete está instalado y la de qué versión hay pasaron a
  ser funciones propias, `paquete_instalado` y `version_del_paquete`, cada una
  con su rama por familia. Así quien las llama pregunta lo que quiere saber y no
  se entera de la distribución, que es lo que ya hacía `usuario_del_servidor`.
- El nombre del gestor se guarda en el módulo del entorno, `dnf` o `yum` según
  cuál haya, porque dentro de la familia Red Hat hay dos y las dos entienden la
  misma orden de instalar.
- La instalación comprueba que el paquete ha quedado instalado. Que el gestor
  falle ya detiene el guion por su cuenta; lo que esto cubre es el otro caso, el
  de un gestor que termina bien sin haber instalado nada.

**Y por el camino, un segundo fallo en la misma línea.** La pregunta era `dpkg
--status`, que termina bien con un paquete **desinstalado que dejó atrás sus
ficheros de configuración**: tiene ficha, y la ficha existe. Sobre una máquina
así el guion anunciaba «ya instalado» de un Apache que no estaba, y seguía
adelante. Ahora lo que decide es el estado que trae la ficha, no que la ficha
exista.

**Lo que está probado, y lo que no.** Los seis casos —las dos familias, un
`yum` sin `dnf`, el paquete ya instalado, el que dejó su ficha y un gestor que
termina bien sin instalar— están probados contra órdenes simuladas, y la versión
anterior falla en los dos casos que esto corrige. **Lo que no hay es una máquina
de la familia Red Hat donde pasarlo de verdad**, así que esa mitad del proyecto
está razonada y probada en seco, no comprobada en su sitio.

### 22. El banco de pruebas va en el repositorio — 08/11/2026

**El problema.** La parte del proyecto que depende de la distribución sólo se
puede comprobar en una máquina de cada familia, y de la familia Red Hat no hay
ninguna. Sin una forma de probarla, cada cambio en esa rama se hace a ciegas y
nadie se entera hasta que alguien la usa.

**Lo que se hizo.** Un banco de siete casos en `pruebas/`, que arranca el
proyecto con un PATH donde sólo están las órdenes falsas de una familia. El
proyecto decide la familia por el gestor que encuentra, así que dándole un PATH
preparado cree estar donde se le diga, y contesta como contestaría allí.

**Lo que se descartó.** Montar una máquina virtual de cada familia para la
prueba. Habría probado más, pero convierte en media hora de arranques lo que
ahora tarda un segundo, y lo que hay que vigilar al tocar estos dos módulos es
precisamente qué orden eligen, que es lo que el banco mira.

**Y lo que sostiene que el banco sirva de algo.** Se ha pasado contra una copia
del proyecto con la versión anterior de la función que instala Apache, y fallan
seis de los siete casos. Un banco que sale verde contra el código roto no está
probando nada, así que esa comprobación es parte de la receta y está escrita en
`pruebas/LEEME.md`.

**Lo que el banco sigue sin demostrar.** Que el proyecto funcione en una máquina
de la familia Red Hat. Prueba que elige las órdenes correctas y que reacciona
bien a lo que contestan; que esas órdenes hagan allí lo que aquí se simula es
otra cosa, y está advertido en el `LEEME.md`.

### 23. El mensaje final dice lo comprobado, no más — 19/12/2026

**El problema.** El guion terminaba con «nodo preparado, con Apache instalado y
respondiendo», y el propósito decía que no se anunciaba un nodo listo «sin
pedirle una página primero». Ninguna de las dos cosas era exacta:
`comprueba_que_responde` mira que el servicio esté activo y abre una conexión al
puerto 80 de la propia máquina, sin pedir ninguna página. Un puerto que escucha
sin ningún sitio detrás daría el mismo resultado.

**Lo que se hizo.** El mensaje dice ahora lo que se ha comprobado —Apache
instalado, servicio activo y puerto 80 aceptando conexiones— y el propósito,
igual. La línea siguiente sigue mandando a comprobarlo desde el navegador, que
es donde se ve si contesta el sitio correcto y si contesta desde fuera.

**Lo que se descartó.** Pedir una página de verdad en la última comprobación.
Haría falta curl o wget, que una máquina recién instalada puede no tener, o
escribir la petición a mano sobre la conexión; y aun así se pediría desde dentro
de la máquina, que es justo lo que no ve un cortafuegos ni un nombre mal
resuelto. Se prefirió que el guion diga con exactitud lo que mira y deje lo
demás a quien está delante.

### 24. Los avisos se repiten al final — 19/12/2026

**El problema.** Un aviso es algo que queda pendiente y no para el guion: una
comprobación de permisos que no ha podido hacerse, una pieza que falta. Salían
en el momento en que ocurrían, a mitad de un recorrido largo de mensajes, y el
guion terminaba igual, anunciando el nodo preparado. Quien leyera sólo el final
—que es lo que se hace con un guion que acaba sin error— no se enteraba de que
una comprobación de seguridad no había llegado a hacerse.

**Lo que se hizo.** Una función nueva en `biblioteca/aviso.sh`, `advierte`, que
escribe el aviso y lo apunta. Al final, `inicio.sh` los repite con su recuento
y, si los hay, el mensaje de nodo preparado lo dice. Todos los avisos del
proyecto pasan ahora por ella.

**Lo que queda abierto.** La comprobación de permisos, cuando no ha podido
terminar, sigue avisando en lugar de detenerse. Ante la duda en una comprobación
de seguridad, detenerse sería el lado barato; se ha dejado así porque el resto
del montaje no depende de esa respuesta y ahora el aviso ya no se pierde, pero
es una decisión discutible y queda dicho.

### 25. La rotación se comprueba entera, no sólo su regla — 19/12/2026

**Sustituye en parte a la 18**, que decía «comprobar que la pieza que ya hay
funciona». Lo que se comprobaba era menos: que existiera la regla en
`/etc/logrotate.d`, y con eso se anunciaba que la rotación la llevaba el
sistema. Esa regla la trae el paquete de Apache, no el de logrotate, así que
puede estar en una máquina donde nadie la lee.

**Lo que se hizo.** La función hace ahora las comprobaciones de
`observaciones/quien-rota-los-registros.txt`: que la regla exista, que logrotate
esté instalado, que la acepte en un ensayo en seco (`-d`, que no toca nada) y
que algo lo lance, el temporizador del sistema o la tarea diaria. Si falta algo,
avisa; no monta nada, por lo mismo que decía la 18.

**Lo que sigue sin comprobarse, y se dice en el mensaje.** Que haya rotado ya.
En un nodo recién montado todavía no le ha tocado, así que exigirlo daría un
aviso falso cada vez.

**Y está probado** con el banco `pruebas/prueba_los_avisos.sh`, que contra la
versión anterior de la función falla en los seis casos de la rotación.

### 26. Lo que el proyecto ya no trae se retira — 19/12/2026

**El problema.** La configuración y los sitios se copian encima en cada pasada,
pero copiar no mira lo que sobra en el destino. Un fichero que se quitaba del
proyecto se quedaba en la máquina, y activo, y el guion anunciaba el nodo
preparado sobre una configuración que el proyecto ya no decía. Pasarlo dos veces
no rompía nada, pero tampoco dejaba la máquina como dice el proyecto.

**Lo que se hizo.** Cada pasada apunta en la carpeta del nodo qué ficheros ha
puesto, y la siguiente compara esa lista con el proyecto. Lo que estaba en la
lista y ya no está en el proyecto se desactiva y se mueve a la carpeta de copias
del nodo, con la fecha en el nombre. No se borra: devolverlo es una orden.

**Por qué la lista.** En la carpeta de destino hay también ficheros de la
distribución y de quien administre la máquina. Sin la lista no hay manera de
saber cuáles puso el proyecto, y retirar a ciegas sería cruzar la misma línea
que la decisión 10 no cruza.

**Lo que no hace.** La primera pasada con esta versión no retira nada, porque
todavía no hay lista con la que comparar, y lo dice. Un fichero que se quitara
del proyecto antes de esa primera pasada hay que retirarlo a mano.

### 27. El certificado se renueva cuando caduca — 19/12/2026

**Completa la 17.** El certificado se generaba para 365 días y, como en la
segunda pasada bastaba con que existiera, pasado un año el guion seguía diciendo
«ya existe» de un certificado caducado.

**Lo que se hizo.** Se mira su fecha. Se genera otro si falta, si ha caducado o
si caduca en menos de 30 días, y no se toca si vale. Regenerarlo en cada pasada
se descartó: cambiaría el certificado cada vez que alguien pasara el guion.

**Tres respuestas, también aquí.** Si el fichero no se puede leer, no se da por
caducado ni se pisa: se avisa, porque no poder leer la fecha no es saber que ha
pasado. La orden que pregunta la fecha devuelve lo mismo en los dos casos, y por
eso se lee el fichero antes de preguntarla.

**Y está probado** con el banco `pruebas/prueba_la_segunda_pasada.sh`, junto con
la decisión 26.

### 28. Las contraseñas con bcrypt, y en los dos nodos — 19/12/2026

**El problema, en dos partes.** Las instrucciones del proyecto daban la orden
`htpasswd` sin opciones, y sin opciones usa una variante de MD5, que es su valor
por omisión desde Apache 2.2.18; el manual de Apache da por seguro bcrypt, con
`-B`. Y daban una sola orden, cuando desde el reparto de carga la zona privada
la sirven los dos nodos, cada uno con su fichero: un usuario dado de alta sólo
en uno no entra cuando el reparto lo manda al otro.

**Lo que se hizo.** Las tres instrucciones —el mensaje del guion,
`zona-privada.conf` e `INSTALACION.md`— dicen ahora `-B` y «en los dos nodos».
Y el guion, en cada pasada, cuenta los usuarios del fichero, para que se pueda
comparar entre los dos nodos, y avisa de los que estén cifrados con MD5: cambiar
la instrucción no arregla a los que ya se dieron de alta con la antigua.

**Por qué no se copia el fichero de un nodo a otro.** Es el precio de no
versionar los secretos: no viajan con el proyecto, así que hay que llevarlos a
cada máquina. El guion no puede hacerlo sin pedir una contraseña por la
conexión, y la herramienta de réplica sólo copia carpetas del usuario.

### 29. La zona privada sabe quién pide de verdad — 19/12/2026

**El problema, medido.** La zona privada exige contraseña y, a la vez, venir de
la red del laboratorio. Desde que hay reparto, la petición llega al sitio de
detrás desde el nodo que reparte, que está en esa red, así que la segunda
condición se cumplía siempre. Medido en un contenedor con Apache 2.4.66: desde
fuera de la red y con contraseña, la zona privada contestaba 200. No daba ningún
síntoma, porque la contraseña se seguía pidiendo.

**Lo que se hizo.** `mod_remoteip` en el sitio de detrás: cree la dirección que
le pasa el que reparte en `X-Forwarded-For`, y sólo si se la pasa él. Medido
después: desde fuera, 403, también con una cabecera falsificada; desde la red y
con contraseña, 200; sin contraseña, 401.

**Por qué `RemoteIPInternalProxy` y no `RemoteIPTrustedProxy`.** La segunda no
acepta como cliente una dirección privada, y en el laboratorio todos los
clientes lo son.

**Lo que queda.** La dirección del que reparte está escrita en
`030-backend.conf`, como la de la red en `zona-privada.conf`. Si cambia
`nodos.conf`, hay que cambiarla allí también.

### 30. El comentario del cifrado dice cómo está ahora — 19/12/2026

`zona-privada.conf` decía que la contraseña viajaba legible «hasta que el
capítulo del cifrado ponga HTTPS». Ya está puesto: el puerto 80 sólo redirige.
Ahora dice por dónde viaja de verdad, incluido el tramo sin cifrar entre el que
reparte y los de detrás, que es aceptable en una red controlada y lo primero que
hay que revisar si deja de serlo.

### 31. Las rutas que cambian con la familia las escribe el guion — 19/12/2026

**El problema, medido.** Los ficheros de configuración usaban la variable
`APACHE_LOG_DIR`, que sólo existe en la familia Debian, y el fichero de claves
con su ruta de Debian. En un contenedor con Rocky Linux 9 la comprobación de
sintaxis fallaba. Nadie lo había visto porque el banco de las familias prueba
los guiones, no la configuración, y el proyecto decía de esa rama que estaba
«probada en seco».

**Lo que se hizo.** El guion escribe en cada máquina
`00-rutas-de-esta-maquina.conf`, con el fichero de claves y, en la familia Red
Hat, la carpeta de los registros. Empieza por `00-` para leerse antes que el
resto, también en la familia Red Hat, donde la configuración y los sitios
comparten carpeta. Medido en Rocky 9 con Apache 2.4.62: pasa la comprobación,
arranca, sirve el sitio de detrás y el de delante por el reparto, y la zona
privada rechaza a quien viene de fuera.

**Lo que no se ha hecho.** Pasar el guion entero en una máquina Red Hat: el
contenedor no tiene gestor de servicios. Y en esa familia el certificado de la
distribución lo genera un servicio al primer arranque; en el contenedor hubo
que generarlo a mano, y en una máquina real no debería hacer falta.

### 32. El certificado lleva todos los nombres, en el campo que se mira — 19/12/2026

**El problema, medido.** El guion generaba el certificado con un solo nombre,
`intranet.test`, y sólo en el CN. `docs.intranet.test` y `www.intranet.test` no
estaban: en dos nodos en contenedores, `curl` rechazaba los dos por nombre que
no coincide. Y los navegadores de hoy no miran el CN, así que en ellos tampoco
valía para `intranet.test`. El comentario de `020-docs-ssl.conf` decía que los
dos sitios compartían certificado; lo compartían, pero no los cubría.

**Lo que se hizo.** Los nombres se leen de los sitios cifrados —su `ServerName`
y sus `ServerAlias`—, no se escriben en el guion, y van en el campo de nombres
alternativos. Un certificado que ya existe y al que le falta alguno se
regenera aunque no haya caducado: si no, el arreglo no llegaría a ninguna
máquina ya montada hasta dentro de un año. Medido: con el certificado nuevo,
los tres nombres dan 200 fiándose sólo de él.

### 33. Sitio por omisión también en el 443 — 19/12/2026

**El problema, medido.** El sitio aburrido sólo existía en el puerto 80. En el
443, el primero que se leía era la intranet, así que `https://` con la
dirección de la máquina la devolvía entera: lo que la decisión del orden
alfabético dice evitar. En un Apache 2.4.66 en contenedores.

**Lo que se hizo.** Un segundo bloque en `000-omision.conf`, en el 443, con el
certificado del laboratorio: sin certificado no hay conexión cifrada que
recoger. Medido: por la dirección, el 443 devuelve el sitio aburrido.

**Lo que queda, en la familia Red Hat.** Allí `ssl.conf` trae su propio sitio
en el 443, sin nombre, y Apache le da el de la máquina. Medido en Rocky 9: por
una dirección cualquiera, antes salía la intranet y ahora el sitio aburrido;
por la dirección propia de la máquina sale, antes y ahora, la página de prueba
de la distribución. No es la intranet, y quitarlo sería editar un fichero de
la distribución que también abre el puerto 443. Se deja así y se dice.

### 34. Varios dominios detrás del reparto: el nombre viaja — 19/12/2026

**El problema, medido.** `docs.intranet.test` no se repartía: se servía del
disco del nodo que la recibía. Seis peticiones, las seis a nodo-a. La misma
carpeta, pedida como `intranet.test/documentacion`, sí se repartía.

**Por qué no bastaba con apuntarla al grupo.** El que reparte pide a los de
detrás con el nombre del nodo, no con el que escribió el visitante, y en el
8080 había un solo sitio. Con un dominio daba igual; con dos, los de detrás no
pueden saber cuál sirven.

**Lo que se hizo.** `ProxyPreserveHost On` en los dos sitios cifrados, para que
el nombre viaje; la documentación se la pide al mismo grupo que la intranet; y
en el 8080, un sitio por nombre, con la intranet primero porque el primero se
queda lo que no encaja. Medido con dos nodos: los dos nombres se reparten tres
y tres, y la zona privada sigue dando 403 desde fuera y 200 desde la red.

**Lo que vigila el banco.** Un nombre nuevo que se reparta sin sitio detrás
saldría como la intranet, sin un error. `pruebas/prueba_los_dominios.sh` lo
comprueba para cada sitio cifrado que reparte.

### 35. Detrás se cree a los dos nodos, no sólo al que reparte — 19/12/2026

**Completa la decisión 29.** Aquella hizo que los de detrás creyeran la
dirección del cliente que les pasa el que reparte, y escribió la de nodo-a.
Pero nodo-b tiene la misma configuración de delante y reparte si se le
pregunta: se midió al preparar la decisión 34.

**El problema, medido.** Con dos nodos en contenedores y nodo-b repartiendo, lo
que llegaba detrás traía la dirección de nodo-b, que es de la red del
laboratorio, y la zona privada dejaba entrar desde fuera a cualquiera con
contraseña: 200, el mismo agujero que cerró la decisión 29, por otra puerta.
No hacía falta ningún relevo: bastaba con llegar al 443 de nodo-b, y la
documentación sólo pedía cerrar el 8080.

**Lo que se hizo.** `RemoteIPInternalProxy` lleva las direcciones de los dos
nodos, en los dos sitios del 8080. Medido: con nodo-b repartiendo, 403 desde
fuera y 200 desde la red. El banco de los dominios comprueba que cada nodo de
`nodos.conf` esté en cada una de esas líneas.

**Lo que se corrigió de paso.** `balanceador.conf` remitía a un «anexo del
relevo» que nunca existió. Ahora dice que no hay código para el relevo
(decisión 20) y remite a la entrega del blog que cuenta cómo se montaría.
