# Laboratorio de Apache HTTP Server

Un proyecto que deja dos máquinas Linux recién instaladas convertidas en un
servidor web completo: con varios sitios, su zona privada, su tráfico cifrado y
el reparto de carga entre las dos. Todo por línea de órdenes, y todo guardado:
no hay un solo paso que haya que recordar.

## Qué resuelve, que no es lo que parece

Lo que parece es que esto instala Apache. Lo que resuelve es otra cosa.

**Buena parte del estado de un servidor no vive en ningún fichero de
configuración.** Que un paquete esté instalado, que un servicio esté habilitado
para volver solo tras un corte, que exista un certificado, que una carpeta
tenga tal dueño: todo eso es el efecto de órdenes que alguien ejecutó una vez.
Quien guarda sólo la configuración y vuelve a montar la máquina se encuentra con
que le falta la mitad del estado, y lo peor es que no sabe qué mitad.

Aquí se guardan las dos cosas: la configuración, en `configuracion/`, y las
órdenes que hacen todo lo demás, en `biblioteca/`.

## Requisitos

- Dos máquinas con Linux, de la familia Debian o de la familia Red Hat. El
  proyecto averigua cuál es y ajusta las rutas y las órdenes; no hay que
  decírselo.
- Privilegios de administrador en las dos.
- Que las dos se vean por red y se puedan llamar por su nombre. Las
  equivalencias de nombres están en `equivalencias-de-nombres.txt` y hay que
  escribirlas a mano, también en el equipo desde el que se abra el navegador.

El laboratorio de referencia es Ubuntu Server 26.04 con Apache 2.4.66. Los
números exactos y por qué no coinciden con la versión del proyecto están en
`documentacion/observaciones/version-anotada.txt`.

**La familia Red Hat está probada a medias, y conviene saber qué mitad.** Los
guiones tienen su rama para ella y se han comprobado con órdenes simuladas
—`bash pruebas/prueba_las_familias.sh`, siete casos—. La configuración se ha
medido en un contenedor con Rocky Linux 9 y Apache 2.4.62: pasa la
comprobación de sintaxis, arranca y sirve los dos sitios y la zona privada
(decisión 31). Hasta el 19/12/2026 **no la pasaba**, porque llevaba rutas de
Debian, y nadie lo había visto porque el banco solo probaba los guiones. Lo que
sigue sin hacerse es pasar el guion entero sobre una máquina Red Hat con su
gestor de servicios, que el contenedor no tiene.

## Uso

En cada nodo, una sola orden:

```bash
sudo ./inicio.sh nodo-a        # en la máquina que atiende y reparte
sudo ./inicio.sh nodo-b        # en la que sirve detrás
```

**Se puede volver a ejecutar tantas veces como se quiera.** Está escrito para
que pasarlo dos veces no rompa nada: cada paso comprueba si ya está hecho y lo
dice. Un guion de puesta en marcha que sólo sirve una vez no es una red de
seguridad.

Para llevar el proyecto de un nodo al otro, sin tener que repetir el trabajo:

```bash
herramientas/replica.sh nodo-b
```

## Qué hay en cada carpeta

```
inicio.sh                    el orden de los pasos, y nada más
biblioteca/                  lo que hace cada paso, un módulo por ámbito
configuracion/               la configuración de Apache que instala el proyecto
    sitios/                  un fichero por sitio atendido
herramientas/                los otros tres guiones, cada uno con su trabajo
pruebas/                     el banco de pruebas, y las órdenes que simula
documentacion/               las decisiones, el estado y cómo se instala
    observaciones/           lo que se midió en la máquina, tal como salió
nodos.conf                   los dos nodos y los dos sitios, por escrito
equivalencias-de-nombres.txt lo que hay que escribir en cada máquina
```

**La biblioteca son diez módulos** y cada uno se ocupa de un ámbito: los
avisos, el entorno de la máquina, las comprobaciones previas, las carpetas, el
servicio, los módulos de Apache, el cifrado, la configuración, los sitios y los
registros. El punto de entrada no hace nada por sí mismo: carga los diez y
ordena los pasos, así que se lee como el índice de lo que le pasa a la máquina.

## Lo que aquí no hay, y es a propósito

**Ninguna contraseña y ninguna clave privada.** El fichero de claves de la zona
privada se crea vacío en la máquina y las claves se añaden allí a mano; el
certificado se genera en la máquina y no viaja. Lo que se versiona es cómo
construir el servidor, no sus secretos: una contraseña que entra una vez en un
repositorio está comprometida aunque se borre después, porque la historia la
conserva.

**El certificado es de laboratorio**, así que el navegador avisará. No es un
fallo del montaje: es la parte que acredita quién eres haciendo su trabajo.

## De dónde sale

De impartir un curso de administración de Apache. El proyecto se fue
construyendo capítulo a capítulo, y lo que hay aquí es el resultado, reordenado
para que se entienda sin el curso delante.

Tres documentos cuentan el resto:

- `documentacion/PROPOSITO.md` — qué problema resuelve y qué defiende. Es el que
  hay que leer primero si lo que quieres saber es si esto te sirve.
- `documentacion/DECISIONES.md` — por qué cada pieza es como es, con lo que se
  descartó y por qué.
- `documentacion/ESTADO-DE-LAS-MAQUINAS.md` — qué hay montado en cada nodo
  cuando el proyecto termina.
