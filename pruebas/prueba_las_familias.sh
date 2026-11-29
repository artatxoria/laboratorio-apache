#!/bin/bash
#
# prueba_las_familias.sh — banco de pruebas de la instalación de Apache en las
# dos familias de distribución.
#
# QUÉ PRUEBA. El módulo del entorno decide la familia por el gestor de paquetes
# que encuentra, y el del servicio instala con las órdenes de esa familia.
# Entre los dos hay siete comportamientos que conviene no perder, y aquí están
# los siete escritos.
#
# CÓMO LO PRUEBA SIN MÁQUINAS. Cada caso arranca un intérprete con un PATH que
# contiene únicamente las órdenes falsas de una familia y las tres órdenes
# reales que los módulos necesitan para cargarse. Con ese PATH el proyecto cree
# estar en esa familia, porque es exactamente ahí donde mira.
#
# LO QUE ESTE BANCO NO DEMUESTRA. Que el proyecto funcione sobre una máquina de
# la familia Red Hat. Prueba que elige las órdenes correctas y que reacciona
# bien a lo que contestan; que esas órdenes hagan en una máquina real lo que
# aquí se simula es otra cosa, y está advertido en el LEEME.md del proyecto.
#
# Uso:    bash pruebas/prueba_las_familias.sh
#
# Devuelve 0 si pasan los siete casos, y 1 si falla alguno.

# SIN «set -e», a propósito: dos de los siete casos esperan que el proyecto
# aborte, y con la salida inmediata activada el primero se llevaría el banco por
# delante.
set -uo pipefail

readonly RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ORDENES_FALSAS="$RAIZ/pruebas/ordenes-falsas"
readonly TEMPORAL="$(mktemp -d)"
trap 'rm -rf "$TEMPORAL"' EXIT

correctos=0
fallidos=0

# ---------------------------------------------------------------------------
# El laboratorio falso
# ---------------------------------------------------------------------------

# Dice qué órdenes falsas tiene una familia.
#
# ES LA TABLA QUE DEFINE CADA MÁQUINA SIMULADA, y por eso está sola en una
# función: lo que distingue a una familia de otra, en lo que al proyecto le
# importa, es exactamente qué órdenes encuentra y cuáles no.
#
# $1 — el nombre de la familia simulada.
#
# Devuelve:
#   Escribe por la salida normal los nombres de las órdenes, separados por
#   espacios. Para la familia desconocida no escribe ninguna.
ordenes_de() {
	case "$1" in
		debian)          printf 'apt-get dpkg-query' ;;
		red-hat)         printf 'dnf rpm' ;;
		red-hat-antiguo) printf 'yum rpm' ;;
		desconocida)     printf '' ;;
		*)               printf '' ;;
	esac
}

# Monta la carpeta de órdenes de una familia simulada y dice dónde está.
#
# LAS TRES ÓRDENES REALES SON LAS JUSTAS. «dirname» y «pwd» las necesita el
# módulo del entorno para deducir la raíz del proyecto, y «cat» la usan las
# órdenes falsas para leer el registro. Cualquier otra que se cuele aquí deja de
# controlar lo que el proyecto encuentra, que es de lo que vive este banco.
#
# $1 — el nombre de la familia simulada.
#
# Devuelve:
#   Escribe la ruta de la carpeta por la salida normal.
monta_familia() {
	local familia="$1"
	local destino="$TEMPORAL/bin-$familia"
	local orden

	mkdir -p "$destino"

	for orden in dirname pwd cat; do
		ln -sf "$(command -v "$orden")" "$destino/$orden"
	done

	for orden in $(ordenes_de "$familia"); do
		ln -sf "$ORDENES_FALSAS/$orden" "$destino/$orden"
	done

	printf '%s' "$destino"
}

# ---------------------------------------------------------------------------
# Un caso de prueba
# ---------------------------------------------------------------------------

# Pasa un caso y dice si ha salido como se esperaba.
#
# EL INTÉRPRETE ARRANCA CON EL ENTORNO VACÍO («env -i») para que no se cuele
# nada de la máquina donde se pasa el banco. Por eso bash se invoca por su ruta
# completa: en el PATH de la prueba no está.
#
# $1 — rótulo del caso, el que se imprime.
# $2 — familia simulada.
# $3 — estado inicial del paquete: lo que diga el registro, o vacío para «el
#      paquete no está en la máquina».
# $4 — «si» o «no», según si el gestor falso llega a instalar.
# $5 — estado de salida que se espera.
# $6... — lo que la salida tiene que contener. Un patrón que empiece por «!»
#      se exige al revés: la salida NO debe contenerlo.
caso() {
	local rotulo="$1" familia="$2" registro_inicial="$3" instala="$4"
	local estado_esperado="$5"
	shift 5

	local registro="$TEMPORAL/registro-$familia.txt"
	local bindir salida estado patron problemas=0

	bindir="$(monta_familia "$familia")"

	rm -f "$registro"
	[[ -n "$registro_inicial" ]] && printf '%s' "$registro_inicial" > "$registro"

	salida="$(env -i \
		PATH="$bindir" \
		FALSO_REGISTRO="$registro" \
		FALSO_GESTOR_INSTALA="$instala" \
		RAIZ="$RAIZ" \
		"$(command -v bash)" -c '
			set -uo pipefail
			source "$RAIZ/biblioteca/aviso.sh"
			source "$RAIZ/biblioteca/entorno.sh"
			source "$RAIZ/biblioteca/servicio.sh"
			echo "familia reconocida: $FAMILIA, gestor: $GESTOR_DE_PAQUETES"
			instala_apache
		' 2>&1)"
	estado=$?

	if (( estado != estado_esperado )); then
		problemas=$((problemas + 1))
		printf '      estado de salida %s, se esperaba %s\n' "$estado" "$estado_esperado"
	fi

	for patron in "$@"; do
		if [[ "$patron" == '!'* ]]; then
			if grep -qF -- "${patron#!}" <<<"$salida"; then
				problemas=$((problemas + 1))
				printf '      la salida NO debía contener: %s\n' "${patron#!}"
			fi
		elif ! grep -qF -- "$patron" <<<"$salida"; then
			problemas=$((problemas + 1))
			printf '      falta en la salida: %s\n' "$patron"
		fi
	done

	if (( problemas == 0 )); then
		correctos=$((correctos + 1))
		printf '  CORRECTO  %s\n' "$rotulo"
	else
		fallidos=$((fallidos + 1))
		printf '  FALLA     %s\n' "$rotulo"
		printf '      --- lo que salió ---\n'
		sed 's/^/      /' <<<"$salida"
	fi
}

# ---------------------------------------------------------------------------
# Los siete casos
# ---------------------------------------------------------------------------

printf '\n  Banco de pruebas: la instalación en las dos familias\n\n'

caso "familia Debian, Apache ya instalado" \
	debian "install ok installed" si 0 \
	"familia reconocida: debian, gestor: apt-get" \
	"ya instalado: apache2" \
	"version en este nodo: 2.4.66-2ubuntu2.6" \
	'!apt-get falso'

# REGRESIÓN. Un paquete desinstalado que dejó atrás sus ficheros de
# configuración conserva su ficha en el registro, y la versión anterior de la
# función decía «ya instalado» sobre una máquina así.
caso "familia Debian, ficha de un paquete desinstalado" \
	debian "deinstall ok config-files" si 0 \
	"instalando apache2 con apt-get" \
	"apt-get falso: refrescando la lista" \
	"instalado:   apache2" \
	'!ya instalado'

# REGRESIÓN. La versión anterior preguntaba e instalaba con las órdenes de la
# familia Debian sin mirar en cuál estaba, así que aquí se estrellaba con un
# «apt-get: orden no encontrada».
caso "familia Red Hat, Apache sin instalar" \
	red-hat "" si 0 \
	"familia reconocida: red-hat, gestor: dnf" \
	"instalando httpd con dnf" \
	"instalado:   httpd" \
	"version en este nodo: 2.4.62-4.el9" \
	'!apt-get'

caso "familia Red Hat antigua: yum y sin dnf" \
	red-hat-antiguo "" si 0 \
	"familia reconocida: red-hat, gestor: yum" \
	"instalando httpd con yum" \
	"instalado:   httpd" \
	'!dnf'

caso "familia Red Hat, el gestor termina bien y no instala" \
	red-hat "" no 1 \
	"dnf termino sin error y httpd no esta instalado" \
	'!instalado:   httpd'

caso "familia Red Hat, Apache ya instalado" \
	red-hat "install ok installed" si 0 \
	"ya instalado: httpd" \
	"version en este nodo: 2.4.62-4.el9" \
	'!dnf falso'

# En esta familia no se llega a instalar nada: el módulo del entorno se detiene
# al cargarse, que es lo que tiene que pasar en una distribución que el
# proyecto no sabe manejar.
caso "distribución sin ningún gestor conocido" \
	desconocida "" si 1 \
	"no reconozco esta distribucion" \
	'!familia reconocida'

# ---------------------------------------------------------------------------
# El resultado
# ---------------------------------------------------------------------------

printf '\n  %s casos correctos, %s fallidos\n\n' "$correctos" "$fallidos"
(( fallidos == 0 ))
