#!/bin/bash
#
# prueba_los_secretos.sh — banco de pruebas de lo que el guion dice del fichero
# de claves y de las rutas que escribe para cada familia.
#
# QUE PRUEBA. Dos correcciones del 19/12/2026 (decisiones 28 y 31):
#
#   · que el guion cuente los usuarios de la zona privada, recuerde que tienen
#     que estar en los dos nodos y avise de los que estan cifrados con MD5;
#   · que el fichero de rutas defina el fichero de claves en las dos familias,
#     y la carpeta de los registros solo en la Red Hat.
#
# LO QUE NO DEMUESTRA. Que Apache lea bien esas rutas, ni que la zona privada
# rechace a quien viene de fuera: eso se midio en contenedores con Apache de
# verdad, y esta contado en las decisiones 29 y 31.
#
# Uso:    bash pruebas/prueba_los_secretos.sh
# Devuelve 0 si pasan todos los casos, y 1 si falla alguno.

# SIN «set -e», como los otros bancos.
set -uo pipefail

readonly RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly TEMPORAL="$(mktemp -d)"
trap 'rm -rf "$TEMPORAL"' EXIT

correctos=0
fallidos=0

# Comprueba un caso y lo apunta.
#
# $1 — nombre del caso.
# $2 — el texto donde mirar.
# $3… — textos que tienen que aparecer; si empiezan por «!», no deben aparecer.
comprueba() {
	local nombre="$1" salida="$2" esperado bien=1
	shift 2

	for esperado in "$@"; do
		if [[ "$esperado" == "!"* ]]; then
			[[ "$salida" == *"${esperado#!}"* ]] && bien=0
		else
			[[ "$salida" != *"$esperado"* ]] && bien=0
		fi
	done

	if (( bien )); then
		printf '  CORRECTO  %s\n' "$nombre"
		correctos=$((correctos + 1))
	else
		printf '  FALLA     %s\n%s\n' "$nombre" "$(sed 's/^/            | /' <<< "$salida")"
		fallidos=$((fallidos + 1))
	fi
}

# Revisa un fichero de claves con la funcion del proyecto.
#
# $1 — el fichero.
revisa() {
	/bin/bash -c '
		source "'"$RAIZ"'/biblioteca/aviso.sh"
		source "'"$RAIZ"'/biblioteca/cifrado.sh"
		revisa_las_claves "'"$1"'"
		repite_los_avisos || printf "CON AVISOS\n"
	' 2>&1
}

# Escribe el fichero de rutas como lo haria el guion en una familia.
#
# $1 — familia: debian o red-hat.
# Devuelve:
#   El contenido del fichero escrito.
rutas_de() {
	local familia="$1" carpeta="$TEMPORAL/rutas-$1"

	mkdir -p "$carpeta"
	/bin/bash -c '
		FAMILIA="'"$familia"'"
		CARPETA_DE_DISPONIBLES="'"$carpeta"'"
		FICHERO_DE_CLAVES=/etc/de-la-familia/claves-intranet
		CARPETA_DE_REGISTROS=/var/log/de-la-familia
		a2enconf() { :; }
		source "'"$RAIZ"'/biblioteca/aviso.sh"
		source "'"$RAIZ"'/biblioteca/configuracion.sh"
		escribe_las_rutas_de_esta_maquina >/dev/null
	' 2>&1
	cat "$carpeta/00-rutas-de-esta-maquina.conf"
}

printf '\n  Banco de pruebas: los secretos\n\n'

# ---------------------------------------------------------------------------
# El fichero de claves
# ---------------------------------------------------------------------------

: > "$TEMPORAL/vacio"
comprueba "fichero vacio: lo dice y da la orden con -B, en los dos nodos" \
	"$(revisa "$TEMPORAL/vacio")" \
	"no deja entrar a nadie" "htpasswd -B" "EN LOS DOS NODOS" '!CON AVISOS'

printf 'ana:$2y$05$abcdefghijklmnopqrstuv\nluis:$2y$05$abcdefghijklmnopqrstuv\n' > "$TEMPORAL/bcrypt"
comprueba "dos usuarios con bcrypt: los cuenta, sin aviso" \
	"$(revisa "$TEMPORAL/bcrypt")" \
	"usuarios en la zona privada: 2" "los mismos en los dos nodos" '!CON AVISOS'

printf 'ana:$apr1$abcdefgh$ijklmnopqrstuvwxyz0123\nluis:$2y$05$abcdefghijklmnopqrstuv\n' > "$TEMPORAL/mezcla"
comprueba "un usuario con MD5: aviso con la orden para rehacerlo" \
	"$(revisa "$TEMPORAL/mezcla")" \
	"1 usuarios de la zona privada estan cifrados con MD5" "CON AVISOS" "htpasswd -B"

# ---------------------------------------------------------------------------
# Las rutas de cada familia
# ---------------------------------------------------------------------------

comprueba "familia Debian: el fichero de claves, sin tocar APACHE_LOG_DIR" \
	"$(rutas_de debian)" \
	"Define CLAVES_DE_LA_INTRANET /etc/de-la-familia/claves-intranet" '!APACHE_LOG_DIR'

comprueba "familia Red Hat: el fichero de claves y la carpeta de registros" \
	"$(rutas_de red-hat)" \
	"Define CLAVES_DE_LA_INTRANET /etc/de-la-familia/claves-intranet" \
	"Define APACHE_LOG_DIR /var/log/de-la-familia"

# ---------------------------------------------------------------------------
# El resultado
# ---------------------------------------------------------------------------

printf '\n  %s casos correctos, %s fallidos\n\n' "$correctos" "$fallidos"
(( fallidos == 0 ))
