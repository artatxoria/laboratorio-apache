# Instalación: de un Linux recién puesto al laboratorio funcionando

Son seis pasos. Los cuatro primeros se hacen a mano una vez por nodo; el quinto
es el que hace todo el trabajo y el sexto comprueba que salió.

**Hazlos en orden y no te adelantes.** Si uno falla, lo que viene después sobra:
resuelve ése antes de seguir.

## 1. Las dos máquinas

Dos instalaciones limpias de Linux, de la familia Debian o de la familia Red
Hat. Da igual si son dos equipos, dos máquinas virtuales o dos contenedores con
sistema completo: el proyecto no supone nada de eso.

Si son de la familia Red Hat, ten presente que de esa rama la configuración
está medida en un contenedor, pero el guion entero no se ha pasado nunca sobre
una máquina: lee la advertencia del `LEEME.md` antes de empezar.

Lo único que importa es que **las dos se vean por red**. En el laboratorio de
referencia están en una red aislada, con las direcciones `192.168.56.11` y
`192.168.56.12`.

## 2. Los nombres

Cada máquina tiene que llamarse como el nodo que es:

```bash
sudo hostnamectl set-hostname nodo-a     # en la primera
sudo hostnamectl set-hostname nodo-b     # en la segunda
```

No es obligatorio: el proyecto avisa si el nombre no cuadra y sigue adelante.
Pero con los nombres puestos, todo lo que se lea después se entiende sin
traducir direcciones.

## 3. Las direcciones, si no son las del laboratorio

Si tus máquinas no tienen las direcciones del laboratorio de referencia, edita
estos dos ficheros y cambia las direcciones. **Los nombres no se cambian**,
porque el resto del proyecto los usa:

- `nodos.conf`
- `equivalencias-de-nombres.txt`

## 4. Las equivalencias de nombres

En cada nodo hay que añadir al fichero de equivalencias del sistema
—`/etc/hosts`— la línea del *otro* nodo y las dos de los sitios. La suya propia
no hace falta: ya la escribió el instalador.

**Y en el equipo desde el que vayas a abrir el navegador van las cuatro**, que
puede ser un tercero y ahí no hay ninguna escrita. Olvidarse de este tercer
equipo es el atasco más habitual: sin él no hay forma de comprobar nada y todo
parece no funcionar sin motivo.

El contenido exacto está en `equivalencias-de-nombres.txt`, y el proyecto te lo
recuerda al terminar.

El proyecto **no escribe ese fichero por su cuenta**, y es deliberado: es un
fichero de la máquina, no del proyecto, y un guion que lo modifique sin pedir
permiso puede romperte la red.

## 5. Pasar el guion

En cada nodo, desde la carpeta del proyecto:

```bash
sudo ./inicio.sh nodo-a
```

Va contando cada paso. Lo que verás es: la identidad del nodo, las carpetas de
trabajo, la instalación de Apache con su versión, el servicio quedando
habilitado, los módulos que activa y los que ya estaban activos, el certificado,
el fichero de claves, la configuración y los sitios, las dos comprobaciones de
seguridad, la rotación de los registros, y la recarga en caliente.

**Si termina con avisos pendientes, los repite al final** y el mensaje de nodo
preparado lo dice. Un aviso no para el guion, pero tampoco es un paso dado: es
algo que queda por resolver a mano, como una comprobación de permisos que no ha
podido hacerse o una rotación de registros que nadie lanza.

**Si para, para por algo.** Todo lo que aborta está escrito para abortar: unos
permisos que dejarían la configuración a merced del servidor, una configuración
que no pasa la comprobación de sintaxis, o un servidor que no contesta aunque el
servicio diga estar activo.

## 6. Comprobarlo desde fuera

Desde el navegador del tercer equipo:

- `http://intranet.test/` — la intranet
- `http://docs.intranet.test/` — su documentación
- `http://nodo-a/` — el sitio por omisión, que es el aburrido a propósito
- `https://intranet.test/` — lo mismo, cifrado, con el aviso del certificado
- `https://docs.intranet.test/` — la documentación, con el mismo certificado
- `https://` y la dirección de la máquina — otra vez el aburrido, no la intranet

Si pides la dirección de la máquina y te sale la página de bienvenida de la
distribución, el sitio por omisión del proyecto no está haciendo su papel. El
porqué está en `DECISIONES.md`, en la decisión sobre el orden alfabético.

## Después: la zona privada

El fichero de claves se crea **vacío**, así que la zona privada no deja entrar a
nadie hasta que añadas a alguien. **En los dos nodos**, porque detrás del reparto
los dos la sirven, y un usuario que sólo esté en uno no entrará cuando le toque
el otro:

```bash
sudo htpasswd -B /etc/apache2/claves-intranet <usuario>
```

En la familia Red Hat el fichero es `/etc/httpd/claves-intranet`.

**Con `-B`**, que cifra con bcrypt. Sin opciones, `htpasswd` usa una variante de
MD5, que es su valor por omisión. Si ya diste de alta a alguien sin `-B`, el
guion lo avisa en la siguiente pasada: vuelve a darlo de alta con la orden de
arriba.

Si no tienes esa orden, está en el paquete `apache2-utils` en la familia Debian
y en `httpd-tools` en la familia Red Hat.
