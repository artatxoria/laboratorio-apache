# Para qué existe este proyecto

## El problema

Un servidor web montado a mano funciona. Lo que no se puede hacer con él es
reconstruirlo, auditarlo ni explicárselo a nadie.

Y no porque falte documentación. Falla algo más básico: **buena parte del estado
de un servidor no vive en ningún fichero.** Que el paquete esté instalado, que
el servicio esté habilitado para volver solo después de un corte, que exista un
certificado con los permisos correctos, que una configuración de la distribución
esté desactivada para que no pise la propia, que una carpeta tenga tal dueño:
nada de eso está escrito en la configuración de Apache. Son efectos de órdenes
que alguien ejecutó una vez, y de las que no queda rastro.

Así que quien guarda los ficheros de configuración —que es lo que todo el mundo
guarda— tiene la mitad del servidor. Lo malo no es que le falte la mitad: es que
no sabe cuál.

Eso se nota en tres momentos, y siempre tarde:

**Al reconstruir.** La máquina se pierde, o hay que montar una igual, y lo que
hay guardado no basta. Se avanza a base de recordar, y lo que no se recuerda
aparece en forma de síntoma raro semanas después.

**Al heredar.** Llegas a un servidor que montó alguien que ya no está. La
configuración se puede leer, pero no dice por qué está así ni qué se decidió a
mano fuera de ella. Y lo primero que hay que averiguar en un servidor ajeno no
es qué cambiar: es qué hay.

**Al defender una decisión.** Alguien pregunta por qué el servidor hace tal
cosa, y la respuesta honesta es que nadie lo decidió: venía así. Un
comportamiento que nadie ha elegido no lo puede defender nadie.

## Qué hace este proyecto al respecto

Guarda **las dos mitades**: la configuración, en `configuracion/`, y las
órdenes que producen todo lo demás, en `biblioteca/`. Con las dos, volver al
punto de partida es pasar un guion; sin ellas, es un ejercicio de memoria.

Y guarda una tercera cosa que no suele guardarse: **por qué cada pieza es como
es.** Está en `DECISIONES.md`, y es lo que convierte un montón de ficheros en
algo que se puede heredar.

## Lo que el proyecto defiende

Son cuatro ideas, y están metidas en el código, no sólo escritas aquí.

**Lo que no se comprueba no está hecho.** Cada paso que cambia algo pregunta
después si el cambio está. Un guion que hace cosas y no verifica ninguna miente
exactamente el día que algo va mal, que es el día en que te fías de él. Por eso
el proyecto no anuncia un nodo listo sin comprobar antes que el servicio está
activo y que el puerto 80 acepta conexiones: «la sintaxis es correcta» no es «el
servidor arranca», y lo aprendió fallando. Y anuncia sólo eso: si el sitio
correcto contesta, y si contesta desde fuera, se comprueba desde el navegador.

**Tres respuestas, no dos.** A una comprobación de seguridad se le puede
contestar que sí, que no, y que no se ha podido comprobar. Juntar la tercera con
una de las otras dos es la peor manera de equivocarse, porque produce
tranquilidad falsa. Este proyecto arrastró ese fallo: la comprobación de
permisos informaba de que estaban bien cuando en realidad no había podido
mirarlos. Está corregido y contado.

**Se averigua, no se supone.** Las rutas, el nombre del usuario con el que corre
el servidor, la familia de la distribución, dónde escribe sus registros: todo
eso se pregunta a la máquina. Un guion atado a la distribución en la que se
escribió sirve donde se escribió y en ningún otro sitio.

**Los secretos no se versionan.** El fichero de claves se crea vacío y el
certificado se genera en la máquina. Lo que se guarda es cómo construir el
servidor, no lo que lo protege. Una contraseña que entra una vez en un
repositorio está comprometida aunque se borre después, porque la historia la
conserva.

## Para quién es

**Para quien administra un Apache** y quiere poder montarlo otra vez sin
depender de su memoria.

**Para quien está aprendiendo a administrarlo.** Cada módulo explica por qué
hace lo que hace, incluidos los fallos que no dan ningún error: el sitio que no
responde sin que nada falle, el registro que se queda a cero para siempre sin un
solo mensaje, la mudanza definitiva que ya no se puede retirar.

**Para quien hereda un servidor ajeno**, como ejemplo de qué conviene dejar
escrito para que el siguiente no tenga que adivinarlo.

## Qué no es

**No es un gestor de configuración**, y no se ha quedado corto: se ha quedado
donde quería. Un gestor de configuración resuelve esto mejor en una instalación
grande, y en cuanto haya que mantener veinte máquinas es lo que hay que usar. La
razón de no usarlo aquí es que entonces lo que se aprende es la herramienta, y
aquí lo que importa es ver qué hace cada orden sobre el sistema. Esto corre con
lo que cualquier Linux ya tiene puesto: un intérprete de órdenes.

**No es una receta para poner en producción tal cual.** Es un laboratorio: el
certificado es de laboratorio, las direcciones son de una red aislada y los
topes están puestos para que se vean los efectos, no para aguantar carga real.
Lo que sirve fuera del laboratorio es el razonamiento de cada decisión, no los
números.

**No es material de curso.** Nació impartiendo uno, pero aquí no hay manual, ni
ejercicios, ni temario: sólo el proyecto y el porqué de cada pieza.

## Por qué está repartido en módulos

Porque empezó siendo un fichero de seiscientas cuarenta líneas, y eso tiene dos
costes que se pagan solos.

El primero es de lectura: en un fichero así no se encuentra lo que se busca, y
quien quiere entender cómo se instala la configuración tiene que pasar por
delante del certificado, los sitios y la rotación de registros.

El segundo se podía medir, y por eso convenció: **la función que escribe los
avisos estaba copiada cuatro veces**, una en cada guion del proyecto. Cuatro
sitios donde corregir la misma cosa. Y al juntarlas se vio que no eran iguales:
tres mandaban los mensajes a la salida normal y una a la de errores, a propósito,
porque su salida normal es el resultado que se encauza a un fichero. Unificarlas
a ciegas habría roto la que estaba bien.

Ahora son diez módulos, uno por ámbito, y el punto de entrada no hace nada por
sí mismo: carga los diez y ordena los pasos. Se lee como el índice de lo que le
pasa a la máquina.
