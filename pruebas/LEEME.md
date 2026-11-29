# Las pruebas del proyecto

Un banco, con siete casos. Se pasa desde la raíz del proyecto y no necesita
máquinas, ni privilegios, ni Apache instalado:

```bash
bash pruebas/prueba_las_familias.sh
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
