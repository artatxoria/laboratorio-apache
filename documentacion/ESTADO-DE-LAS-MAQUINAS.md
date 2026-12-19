# Estado de las máquinas

Qué hay montado en cada nodo cuando el proyecto termina de pasar. Sirve para dos
cosas: saber qué esperar sin leerse el código, y comparar con lo que de verdad
haya en una máquina el día que algo no cuadre.

**Los datos del entorno —versiones, rutas medidas, números de rendimiento—
están en `observaciones/`, tal como salieron de la máquina.** Aquí no se
duplican: un dato escrito en dos sitios acaba mintiendo en uno de los dos.

## Los dos nodos

| nodo | dirección | papel |
|---|---|---|
| `nodo-a` | 192.168.56.11 | delante: atiende las peticiones y reparte |
| `nodo-b` | 192.168.56.12 | detrás: sirve lo mismo y no está publicado |

**Son dos desde el primer momento** aunque casi todo el trabajo se haga en el
primero. Montar el segundo al final obligaría a repetir en él todo lo hecho en
el primero.

Las direcciones son las del laboratorio de referencia y hay que ajustarlas a la
red donde se monte. **Los nombres no se cambian**, porque el resto del proyecto
los usa. Están declarados en `nodos.conf`.

## Los dos sitios

| nombre | lo atiende | qué es |
|---|---|---|
| `intranet.test` | nodo-a, que la reparte | la intranet |
| `docs.intranet.test` | nodo-a, que la reparte | su documentación |

Los dos nombres llegan a nodo-a, y los dos se reparten entre los dos nodos: el
nombre pedido viaja hasta detrás, y cada nodo tiene un sitio para cada uno en
el 8080. El certificado lleva los dos, más `www.intranet.test`.

La terminación `.test` está reservada para pruebas a propósito: nunca va a
existir como dominio real, así que nada de lo que se monte aquí puede chocar con
algo de Internet. **No se usa `.local`**, que está reservada para el
descubrimiento automático de equipos y en muchos sistemas se resuelve por otro
camino.

## Lo que queda en cada nodo

### Paquete y servicio

- Apache instalado por paquete, en la versión de la distribución. La anotada
  está en `observaciones/version-anotada.txt`.
- El servicio **habilitado**, no sólo arrancado: vuelve solo al encender.
- Los procesos que atienden peticiones corren con el usuario del servidor, que
  el proyecto averigua en lugar de suponerlo —`www-data` en la familia Debian—.

### Carpetas de trabajo

```
/opt/laboratorio/<nodo>/           trabajo de este nodo
/opt/laboratorio/<nodo>/copias     copias previas a cada cambio arriesgado,
                                   y lo retirado porque el proyecto ya no lo trae
/opt/laboratorio/<nodo>/instalada-la-configuracion.txt
/opt/laboratorio/<nodo>/instalados-los-sitios.txt
                                   lo que el proyecto puso en la última pasada,
                                   para saber qué retirar en la siguiente
```

### Contenido servido

```
/srv/intranet/            la intranet
/srv/docs-intranet/       su documentación
/srv/omision/             el sitio por omisión, aburrido a propósito
```

Cada una con su propia página, para que al pedir una dirección se vea cuál ha
contestado. **El proyecto no pisa una página que ya esté**: lo que haya puesto
ahí quien lo use es suyo.

### Configuración propia

Cuatro ficheros en la carpeta de disponibles de la distribución, activados con
su orden:

- `intranet.conf` — el grueso de las decisiones del proyecto
- `zona-privada.conf` — quién puede entrar en la parte restringida
- `balanceador.conf` — el grupo de reparto
- `rendimiento.conf` — los topes y ajustes

**El fichero principal de la distribución queda exactamente como vino del
paquete.** Y la configuración de seguridad de la distribución queda
**desactivada**, con sus tres decisiones reescritas en la propia; el porqué es la
decisión 12.

### Sitios

Seis ficheros, y el número del principio es parte del contenido: la carpeta se
lee por orden alfabético.

| fichero | puerto | qué hace |
|---|---|---|
| `000-omision.conf` | 80 y 443 | el sitio por omisión: contesta a lo que no encaja |
| `010-intranet.conf` | 80 | sólo redirige al cifrado |
| `010-intranet-ssl.conf` | 443 | la intranet, y **no sirve del disco**: se lo pide al grupo |
| `020-docs.conf` | 80 | sólo redirige al cifrado |
| `020-docs-ssl.conf` | 443 | la documentación, y tampoco sirve del disco: se la pide al grupo |
| `030-backend.conf` | 8080 | lo que cada nodo sirve para el grupo: un sitio por nombre |

### El reparto

El grupo tiene los dos nodos por el puerto 8080, cada uno con su marca de ruta.
Reparte por quién está menos ocupado, mantiene a cada visitante en el nodo que
le tocó mediante una galleta, y aparta un nodo cuando devuelve un error de
servidor o cuando no contesta a tiempo. Los valores exactos están en
`balanceador.conf`, comentados uno a uno.

### Módulos de Apache activos

Los que usan las directivas escritas, y ni uno más: cabeceras, compresión,
caducidades, página de estado, cifrado, y los cuatro del reparto.

**Uno de ellos está puesto aunque el reparto use otro método**, y no es un
descuido: es el método por omisión, el grupo se crea con él antes de que la
configuración lo cambie, y sin su módulo **el servidor no arranca**. La
comprobación de sintaxis, además, dice que todo está bien.

### Cifrado

```
/etc/ssl/private/intranet.key     la clave privada, permisos 600
/etc/ssl/certs/intranet.crt       el certificado, de laboratorio: 365 días,
                                  y se renueva al pasar el guion si le quedan
                                  menos de 30 o si le falta algún nombre
```

El certificado lleva **todos los nombres de los sitios cifrados**, que el guion
lee de los propios sitios, en el campo de nombres alternativos: es el que miran
los navegadores.

El proyecto pone esos permisos **y después comprueba que se los ha puesto**. Si
no cuadran, se detiene.

### Zona privada

```
/etc/apache2/claves-intranet      permisos 640, lo lee el servidor y nadie más
                                  (/etc/httpd/claves-intranet en la familia Red Hat)
```

**Se crea vacío.** Hasta que no se añada a alguien, no entra nadie. Está fuera
de lo que el servidor publica a propósito. Los usuarios se cifran con bcrypt
(`htpasswd -B`), y el guion avisa de los que estén con MD5.

**Hay uno en cada nodo, y tienen que tener los mismos usuarios**: detrás del
reparto, los dos sirven la zona privada. El guion dice en cada pasada cuántos
usuarios hay, para compararlo entre los dos.

**Pide las dos cosas, contraseña y venir de la red del laboratorio**, y la
segunda sólo vale porque el sitio de detrás sabe quién pide de verdad
(`mod_remoteip`, en `030-backend.conf`). Sin eso, toda petición parecería venir
del nodo que reparte.

### Rutas de esta máquina

```
00-rutas-de-esta-maquina.conf     en la carpeta de configuraciones; lo genera
                                  el guion y no está en el proyecto
```

Las dos rutas que cambian de una familia a otra: el fichero de claves y, en la
familia Red Hat, la carpeta de los registros.

### Registros

Donde la distribución los pone, y de dónde sale esa ruta, en
`observaciones/donde-escribe-el-servidor.txt`. Lo que importa no es la ruta: es
saber sacarla en una máquina que haya montado otro.

**La rotación la lleva el mecanismo del sistema** y el proyecto no monta otra:
sólo comprueba que la regla está, que logrotate la lee y la acepta, y que algo
lo lanza, y lo dice. Dos mecanismos a la vez hacen desaparecer las
trazas sin un solo mensaje de error.

## Qué comprobar cuando algo no cuadra

En este orden, que es el de lo más barato a lo más caro:

1. **¿Qué contesta cada dirección?** Si la dirección de la máquina devuelve la
   página de bienvenida de la distribución, su sitio por omisión sigue activo.
   Con una excepción conocida: en la familia Red Hat, la dirección propia de la
   máquina con `https` la recoge el sitio que trae `ssl.conf`, y devuelve la
   página de prueba de la distribución. Ver la decisión 33.
2. **¿Qué dice el registro de errores?** Antes que cualquier otra cosa. Buscar
   un fallo del servidor en el registro de acceso es la forma más habitual de
   concluir que ahí no pone nada.
3. **¿Coincide la versión con la anotada?** Un servidor que no hace lo que la
   documentación supone casi siempre está en otra versión.
4. **¿Qué módulos tiene puestos esta máquina?** Hay una herramienta que compara
   los de los dos nodos: `herramientas/compara-los-modulos.sh`.
5. **¿Qué hay instalado que el proyecto no haya puesto?**
   `herramientas/inventario.sh`.
