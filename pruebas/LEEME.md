# Las pruebas del proyecto

Cinco bancos, con siete, nueve, nueve, cinco y trece casos. Se pasan desde la raíz
del proyecto y no necesitan máquinas, ni privilegios, ni Apache instalado:

```bash
bash pruebas/prueba_las_familias.sh
bash pruebas/prueba_los_avisos.sh
bash pruebas/prueba_la_segunda_pasada.sh
bash pruebas/prueba_los_secretos.sh
bash pruebas/prueba_los_dominios.sh
```

Dice `CORRECTO` o `FALLA` por caso, imprime el recuento y termina mal si falla
alguno, para que se pueda encadenar con otra cosa.

## Qué prueba

La parte del proyecto que depende de la distribución: que reconozca la familia,
que elija las órdenes de esa familia y que reaccione bien a lo que contestan.
Los siete casos son éstos:

| Caso | Lo que comprueba |
|---|---|
| Familia Debian, Apache ya instalado | Que lo diga y **no llame al gestor** |
| Familia Debian, ficha de un paquete desinstalado | Que lo instale, porque no está |
| Familia Red Hat, Apache sin instalar | Que use `dnf` y no `apt-get` |
| Familia Red Hat antigua | Que reconozca `yum` cuando no hay `dnf` |
| El gestor termina bien y no instala | Que **aborte** en lugar de anunciar un nodo listo |
| Familia Red Hat, Apache ya instalado | Que lea la versión con `rpm` |
| Distribución sin gestor conocido | Que el proyecto se detenga al cargarse |

**Dos de ellos son de regresión**, y por eso están escritos. Son los dos fallos
que arrastraba la función que instala Apache, los dos del mismo origen: preguntar
e instalar con las órdenes de una familia sin mirar en cuál se está. El relato
completo es la decisión 21 de `../documentacion/DECISIONES.md`.

## El segundo banco: los avisos y la rotación

Nueve casos, de dos correcciones que se hicieron juntas el 19/12/2026 y que
cuentan las decisiones 24 y 25 de `../documentacion/DECISIONES.md`:

| Caso | Lo que comprueba |
|---|---|
| Sin avisos | Que el final no repita nada |
| Dos avisos | Que se apunten y se repitan al final, con el recuento |
| Aviso con detalle | Que al final vaya sólo la línea principal |
| Sin regla de rotación | Que avise sin afirmar que no la hay |
| Regla sin logrotate | Que avise de que nadie la lee |
| Regla que logrotate no acepta | Que avise y diga cómo repasarla |
| Regla válida que nada lanza | Que avise |
| Todo en orden, con temporizador | Que lo diga sin avisos |
| Todo en orden, con la tarea diaria | Que lo diga sin avisos |

Cada caso carga los módulos en un intérprete aparte, con un PATH donde sólo
están un `logrotate` y un `systemctl` falsos que contestan lo que el caso pide,
y con las rutas de las reglas y de la tarea diaria apuntando a una carpeta
temporal. **No demuestra** que logrotate acepte de verdad la regla de la
distribución ni que el temporizador funcione: eso lo dice la máquina al pasar
el guion.

Contra la versión anterior de la comprobación de la rotación fallan los seis
casos de la rotación.

## El tercer banco: la segunda pasada

Nueve casos, de las dos correcciones que cuentan las decisiones 26 y 27:

| Caso | Lo que comprueba |
|---|---|
| Primera pasada | Que diga que no tiene con qué comparar y no retire nada |
| Segunda pasada sin cambios | Que no retire nada |
| Un fichero quitado del proyecto | Que se desactive y se aparte a las copias |
| Un fichero que no puso el proyecto | Que no se toque |
| Familia Red Hat | Que se aparte sin orden de desactivar |
| Certificado que falta | Que lo diga |
| Certificado de un año | Que valga |
| Certificado que caduca dentro del margen | Que se renueve |
| Certificado ilegible | Que no se confunda con uno caducado |

Las carpetas son temporales y la orden que desactiva es falsa; los
certificados se generan con el openssl de verdad. **No demuestra** que
`a2disconf` y `a2dissite` desactiven de verdad, ni la llamada desde
`inicio.sh`: eso lo dice la máquina al pasar el guion. Contra la versión
anterior falla entero, porque las funciones que prueba no existían.

## El cuarto banco: los secretos

Cinco casos, de las decisiones 28 y 31: que el guion cuente los usuarios de la
zona privada y recuerde que tienen que estar en los dos nodos, que avise de los
cifrados con MD5, y que el fichero de rutas defina lo que toca en cada familia.

**Lo que no prueba**, y se midió aparte con Apache de verdad en contenedores:
que la zona privada rechace a quien viene de fuera de la red (decisión 29) y
que la configuración pase y sirva en la familia Red Hat (decisión 31).

## El quinto banco: los dominios

Trece casos, de las decisiones 32 a 35. Del certificado: que los nombres salgan
de los sitios cifrados, que uno con el nombre solo en el CN o al que le falte
alguno no se dé por bueno, que `docs.intranet.test` no haga pasar por presente
a `intranet.test`, y que el que genera el guion los lleve todos. De los sitios:
que el de omisión se lea el primero y esté en el 80 y en el 443, y que cada
sitio cifrado que reparte pase el nombre y tenga detrás un sitio para cada
nombre suyo. Y de los nodos: que detrás se crea la dirección del cliente que
pase cualquiera de los de `nodos.conf`, en cada sitio del 8080.

**Lo que no prueba**, y se midió aparte con dos nodos en contenedores: que
Apache elija de verdad el sitio por el nombre, y que el certificado valga para
los tres nombres. Contra la versión anterior falla en seis de los diez casos que
puede ejecutar.

## Cómo lo prueba sin máquinas

El módulo del entorno decide la familia por el gestor de paquetes **que
encuentra en el PATH**. El banco se aprovecha de eso: para cada caso arranca un
intérprete con el entorno vacío y un PATH que contiene únicamente las órdenes
falsas de una familia, más las tres órdenes reales que los módulos necesitan
para cargarse —`dirname` y `pwd`, que usa el módulo del entorno para deducir la
raíz, y `cat`, que usan las órdenes falsas—. Con ese PATH el proyecto cree estar
en esa familia, porque es exactamente ahí donde mira.

Las órdenes falsas están en `ordenes-falsas/`, una por fichero, y **no se
reparten por carpetas**: el reparto vive en la función `ordenes_de` del banco,
que es la tabla que define cada máquina simulada. Así `rpm` no está duplicado
entre las dos variantes de la familia Red Hat, y para añadir una máquina nueva
basta con una línea.

El estado del paquete vive en un fichero, el que diga `FALSO_REGISTRO`, y las
órdenes falsas lo leen y lo escriben. Eso es lo que permite probar la secuencia
entera —preguntar, instalar y volver a preguntar—, que es donde estaba el fallo.
La variable `FALSO_GESTOR_INSTALA` puesta a `no` hace que el gestor termine bien
sin instalar nada, que es el caso raro del quinto.

## Lo que este banco no demuestra

**Que el proyecto funcione sobre una máquina de la familia Red Hat.** Prueba que
elige las órdenes correctas y que reacciona bien a lo que contestan; que esas
órdenes hagan en una máquina real lo que aquí se simula es otra cosa, y no está
comprobado. La advertencia está también en el `LEEME.md` del proyecto, que es
donde la va a leer quien lo use.

## Si se toca el módulo del servicio o el del entorno

Se pasa el banco. Y si el cambio añade un comportamiento que merezca conservarse,
se le añade su caso: son seis líneas y la función `caso` ya hace el trabajo.

Para comprobar que el banco sigue sirviendo de algo, lo que se hace es romper el
código a propósito en una copia del proyecto y pasarlo ahí. Con la versión
anterior de la función que instala Apache fallan seis de los siete casos; un
banco que sale verde contra el código roto no está probando nada.
