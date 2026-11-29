#!/bin/bash
#
# inventario.sh — levanta acta del estado de la configuración de un servidor
# Apache, sin tocar nada.
#
# PARA QUÉ. Para el primer día en una máquina que montó otro, antes de cambiar
# nada: deja en un fichero lo que el servidor lee de verdad, los sitios que
# atiende, los módulos que tiene cargados y las rutas que le han quedado
# resueltas. Eso es lo que permite demostrar qué había cuando llegaste, y lo
# que se compara después de cada cambio.
#
# NO MODIFICA NADA, Y SE PUEDE PASAR EN UN SERVIDOR QUE ESTÁ SIRVIENDO. Las
# cuatro consultas van con -t, que lee la configuración, contesta y se va: no
# arranca el servidor, no lo para y no lo recarga.
#
# EL FICHERO QUE DEJA SE PUEDE SACAR DE LA MÁQUINA, al contrario que los
# ficheros de configuración: los volcados no llevan dentro ni una línea de
# configuración, sólo rutas, nombres de módulo y valores resueltos. No hay
# nada que se pueda filtrar ahí. Y guardarlo fuera es justamente el sentido de
# levantar acta: un acta que se queda en la máquina cuyo estado documenta se
# pierde con ella.
#
# LA FECHA SE PIDE CON -I Y NO CON UN FORMATO: da el mismo 2026-11-04 y se
# escribe sin el signo de tanto por ciento, que es un carácter que al copiarlo
# de un PDF llega con un espacio delante y rompe la orden sin decir por qué.
#
# Uso:    sudo ./inventario.sh [carpeta de destino]
#         Sin argumento, lo deja en la carpeta en la que estés.

set -euo pipefail

# ---------------------------------------------------------------------------
# Constantes
# ---------------------------------------------------------------------------

# LOS CUATRO VOLCADOS, EN EL ORDEN EN QUE SE LEEN DESPUÉS. Primero el árbol de
# ficheros, que es el mapa; después los sitios, los módulos y las rutas ya
# resueltas, que son lo que ese mapa produce.
readonly VOLCADOS=(DUMP_INCLUDES DUMP_VHOSTS DUMP_MODULES DUMP_RUN_CFG)

# ---------------------------------------------------------------------------
# Funciones
# ---------------------------------------------------------------------------

# Los avisos son del proyecto, no de este guion: viven en biblioteca/aviso.sh y
# los comparten los cuatro. Estaban escritos cuatro veces, una en cada uno.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../biblioteca" && pwd)/aviso.sh"

# Deja en pie el nombre del envoltorio de esta máquina.
#
# NO ES EL MISMO EN LAS DOS FAMILIAS: en la de Debian se llama apachectl y en
# la de Red Hat, según la versión, apachectl o apache2ctl. Se prueban los dos
# en lugar de suponer uno.
envoltorio_de_apache() {
	local candidato
	for candidato in apachectl apache2ctl; do
		if command -v "$candidato" >/dev/null 2>&1; then
			echo -n "$candidato"
			return 0
		fi
	done
	aborta "no encuentro ni apachectl ni apache2ctl: en esta maquina no hay Apache instalado, o no esta en el PATH"
}

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------

main() {
	# SE EXIGE ADMINISTRADOR AUNQUE NO SE ESCRIBA NADA: leer la configuracion
	# de Apache lo necesita, y sin privilegios los volcados salen a medias o no
	# salen. Mejor negarse que dejar un acta incompleta.
	[[ "$(id -u)" -eq 0 ]] || aborta "hay que ejecutarlo con privilegios: sudo ./inventario.sh"

	local destino="${1:-.}"
	[[ -d "$destino" ]] || aborta "no existe la carpeta de destino: $destino"

	local envoltorio fichero volcado
	envoltorio="$(envoltorio_de_apache)"
	fichero="$destino/inventario-$(hostname)-$(date -I).txt"

	echo
	echo "  Levantando acta de la configuracion de «$(hostname)»"
	echo

	# SE ESCRIBE TODO AL FICHERO, LOS ERRORES TAMBIEN. Lo que el servidor diga
	# por el canal de errores forma parte del acta: un acta a la que le falta
	# lo que se fue por otro canal no es un acta.
	{
		echo "# Inventario de $(hostname), $(date -Is)"
		echo "# Tomado con $envoltorio -t -D, sin modificar nada."
		for volcado in "${VOLCADOS[@]}"; do
			echo
			echo "===== $volcado ====="
			"$envoltorio" -t -D "$volcado" || echo "(esta consulta ha fallado)"
		done
	} > "$fichero" 2>&1

	for volcado in "${VOLCADOS[@]}"; do
		informa "$volcado recogido"
	done

	informa "acta en $fichero ($(wc -l < "$fichero") lineas)"
	echo
	echo "  Sacala de la maquina: no lleva dentro ninguna configuracion,"
	echo "  asi que se puede copiar sin riesgo, y aqui no sirve de nada."
	echo
}

main "$@"
