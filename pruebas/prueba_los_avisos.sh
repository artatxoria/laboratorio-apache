#!/bin/bash
#
# prueba_los_avisos.sh — banco de pruebas de los avisos pendientes y de la
# comprobacion de la rotacion de los registros.
#
# QUE PRUEBA. Dos cosas que se corrigieron juntas el 19/12/2026:
#
#   · que un aviso quede apuntado y se repita al final, en lugar de perderse a
#     mitad de la salida;
#   · que la comprobacion de la rotacion no anuncie que la lleva el sistema
#     solo porque exista la regla, sino que mire tambien quien la lee, si la
#     acepta y quien la lanza.
#
# COMO LO PRUEBA SIN TOCAR LA MAQUINA. Cada caso carga los modulos en un
# interprete aparte, con un PATH que solo tiene las ordenes falsas que ese caso
# necesita, y con las dos rutas de la rotacion apuntando a una carpeta
# temporal. Asi da igual lo que haya instalado en el equipo donde se pasa.
#
# LO QUE NO DEMUESTRA. Que logrotate de verdad acepte la regla de la
# distribucion, ni que el temporizador funcione: aqui las dos ordenes son
# falsas y contestan lo que el caso les pide.
#
# Uso:    bash pruebas/prueba_los_avisos.sh
# Devuelve 0 si pasan todos los casos, y 1 si falla alguno.

# SIN «set -e», como el otro banco: varios casos esperan que una funcion
# devuelva distinto de cero.
set -uo pipefail

readonly RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly TEMPORAL="$(mktemp -d)"
trap 'rm -rf "$TEMPORAL"' EXIT

correctos=0
fallidos=0

# Prepara una maquina simulada para la rotacion.
#
# $1 — carpeta del caso.
# $2 — «si» si existe la regla de rotacion.
# $3 — «si», «no» o «falla»: si hay logrotate y si acepta la regla.
# $4 — «temporizador», «cron» o «nada»: quien lanza logrotate.
prepara_maquina() {
	local carpeta="$1" regla="$2" logrotate="$3" lanzador="$4"

	mkdir -p "$carpeta/bin" "$carpeta/reglas"
	[[ "$regla" == "si" ]] && printf '/var/log/apache2/*.log {\n}\n' > "$carpeta/reglas/apache2"

	case "$logrotate" in
		si)    printf '#!/bin/bash\nexit 0\n' > "$carpeta/bin/logrotate" ;;
		falla) printf '#!/bin/bash\nexit 1\n' > "$carpeta/bin/logrotate" ;;
	esac
	[[ -f "$carpeta/bin/logrotate" ]] && chmod +x "$carpeta/bin/logrotate"

	if [[ "$lanzador" == "temporizador" ]]; then
		printf '#!/bin/bash\necho enabled\n' > "$carpeta/bin/systemctl"
	else
		printf '#!/bin/bash\necho disabled\nexit 1\n' > "$carpeta/bin/systemctl"
	fi
	chmod +x "$carpeta/bin/systemctl"

	if [[ "$lanzador" == "cron" ]]; then
		printf '#!/bin/sh\n' > "$carpeta/tarea-diaria"
		chmod +x "$carpeta/tarea-diaria"
	fi
}

# Ejecuta la comprobacion de la rotacion en la maquina simulada y repite los
# avisos, como hace el guion al final.
#
# $1 — carpeta del caso.
# Devuelve:
#   Lo que escribe el guion, por la salida normal.
ejecuta_rotacion() {
	local carpeta="$1"

	PATH="$carpeta/bin" \
	CARPETA_DE_REGLAS_DE_ROTACION="$carpeta/reglas" \
	TAREA_DIARIA_DE_ROTACION="$carpeta/tarea-diaria" \
	/bin/bash -c '
		PAQUETE_DE_APACHE=apache2
		source "'"$RAIZ"'/biblioteca/aviso.sh"
		source "'"$RAIZ"'/biblioteca/registros.sh"
		comprueba_la_rotacion
		repite_los_avisos || printf "CON AVISOS\n"
	' 2>&1
}

# Comprueba un caso y lo apunta.
#
# $1 — nombre del caso.
# $2 — la salida obtenida.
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

printf '\n  Banco de pruebas: los avisos pendientes y la rotacion\n\n'

# ---------------------------------------------------------------------------
# Los avisos
# ---------------------------------------------------------------------------

salida="$(/bin/bash -c '
	source "'"$RAIZ"'/biblioteca/aviso.sh"
	informa "un paso normal"
	repite_los_avisos && printf "SIN AVISOS\n"
')"
comprueba "sin avisos, el final no repite nada" "$salida" \
	"SIN AVISOS" '!Quedan'

salida="$(/bin/bash -c '
	source "'"$RAIZ"'/biblioteca/aviso.sh"
	advierte "primero" "con su detalle"
	informa "un paso normal"
	advierte "segundo"
	repite_los_avisos || printf "CON AVISOS\n"
')"
comprueba "dos avisos se apuntan y se repiten al final" "$salida" \
	"AVISO: primero" "con su detalle" "Quedan 2 avisos pendientes" \
	"- primero" "- segundo" "CON AVISOS"

# El detalle sale en su momento, pero no se repite: al final va solo la linea
# principal, para que el resumen se lea de un vistazo.
comprueba "el detalle no se repite en el resumen" "$salida" \
	'!- con su detalle'

# ---------------------------------------------------------------------------
# La rotacion
# ---------------------------------------------------------------------------

prepara_maquina "$TEMPORAL/sin-regla" no si temporizador
comprueba "sin regla: aviso, sin afirmar que no la haya" "$(ejecuta_rotacion "$TEMPORAL/sin-regla")" \
	"no encuentro la regla" "CON AVISOS" '!no hay rotacion'

prepara_maquina "$TEMPORAL/sin-logrotate" si no temporizador
comprueba "regla sin logrotate: nadie la lee" "$(ejecuta_rotacion "$TEMPORAL/sin-logrotate")" \
	"logrotate no esta instalado" "CON AVISOS"

prepara_maquina "$TEMPORAL/regla-mala" si falla temporizador
comprueba "regla que logrotate no acepta" "$(ejecuta_rotacion "$TEMPORAL/regla-mala")" \
	"logrotate no acepta la regla" "CON AVISOS"

prepara_maquina "$TEMPORAL/sin-lanzador" si si nada
comprueba "regla valida que nadie lanza" "$(ejecuta_rotacion "$TEMPORAL/sin-lanzador")" \
	"no encuentro nada que lance logrotate" "CON AVISOS"

prepara_maquina "$TEMPORAL/con-temporizador" si si temporizador
comprueba "todo en orden, con temporizador" "$(ejecuta_rotacion "$TEMPORAL/con-temporizador")" \
	"lanzada por el temporizador" '!CON AVISOS'

prepara_maquina "$TEMPORAL/con-cron" si si cron
comprueba "todo en orden, con la tarea diaria" "$(ejecuta_rotacion "$TEMPORAL/con-cron")" \
	"lanzada por la tarea diaria" '!CON AVISOS'

# ---------------------------------------------------------------------------
# El resultado
# ---------------------------------------------------------------------------

printf '\n  %s casos correctos, %s fallidos\n\n' "$correctos" "$fallidos"
(( fallidos == 0 ))
