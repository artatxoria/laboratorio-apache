#!/bin/bash
#
# prueba_la_segunda_pasada.sh — banco de pruebas de lo que la segunda pasada
# del guion tiene que dejar como dice el proyecto.
#
# QUE PRUEBA. Dos correcciones del 19/12/2026 (decisiones 26 y 27):
#
#   · que un fichero de configuracion o de un sitio que el proyecto ya no trae
#     se retire de la maquina, y que no se toque nada que no puso el proyecto;
#   · que el certificado de laboratorio se renueve cuando caduca, y que no se
#     pise uno que no se puede leer.
#
# COMO LO PRUEBA SIN TOCAR LA MAQUINA. Las carpetas de origen, de destino y de
# copias son temporales, y la orden que desactiva en la familia Debian es una
# falsa que apunta a quien la llama. Los certificados se generan con el
# openssl de verdad, con la validez que pide cada caso.
#
# LO QUE NO DEMUESTRA. Que a2disconf y a2dissite desactiven de verdad, ni que
# Apache acepte el certificado nuevo: eso lo dice la maquina al pasar el guion.
#
# Uso:    bash pruebas/prueba_la_segunda_pasada.sh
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

# Pasa la retirada y la lista de lo instalado sobre unas carpetas temporales,
# como hace el guion en cada pasada.
#
# $1 — carpeta del caso.
# $2 — familia: debian o red-hat.
# Devuelve:
#   Lo que escribe el guion, mas el registro de la orden falsa y el contenido
#   de las carpetas al terminar.
pasa() {
	local carpeta="$1" familia="$2"

	PATH="$carpeta/bin:$PATH" /bin/bash -c '
		FAMILIA="'"$familia"'"
		source "'"$RAIZ"'/biblioteca/aviso.sh"
		source "'"$RAIZ"'/biblioteca/configuracion.sh"
		retira_lo_que_ya_no_esta "'"$carpeta"'/lista" "'"$carpeta"'/destino" \
			"'"$carpeta"'/origen" a2disconf "'"$carpeta"'/copias"
		cp "'"$carpeta"'"/origen/*.conf "'"$carpeta"'/destino/"
		apunta_lo_instalado "'"$carpeta"'/lista" "'"$carpeta"'/origen"
	' 2>&1
	printf 'DESACTIVADOS: %s\n' "$(cat "$carpeta/desactivados" 2>/dev/null)"
	printf 'DESTINO: %s\n' "$(ls "$carpeta/destino" | tr '\n' ' ')"
	printf 'COPIAS: %s\n' "$(ls "$carpeta/copias" 2>/dev/null | tr '\n' ' ')"
}

# Prepara un caso: el proyecto con dos ficheros y un destino con uno ajeno.
#
# $1 — carpeta del caso.
prepara() {
	local carpeta="$1"

	mkdir -p "$carpeta"/{bin,origen,destino}
	printf '#!/bin/bash\necho "$1" >> "%s/desactivados"\n' "$carpeta" > "$carpeta/bin/a2disconf"
	chmod +x "$carpeta/bin/a2disconf"
	printf 'propio\n' > "$carpeta/origen/uno.conf"
	printf 'propio\n' > "$carpeta/origen/dos.conf"
	printf 'de la distribucion\n' > "$carpeta/destino/ajeno.conf"
}

printf '\n  Banco de pruebas: la segunda pasada\n\n'

# ---------------------------------------------------------------------------
# Lo que el proyecto ya no trae
# ---------------------------------------------------------------------------

prepara "$TEMPORAL/debian"
salida="$(pasa "$TEMPORAL/debian" debian)"
comprueba "primera pasada: lo dice y no retira nada" "$salida" \
	"nada con que comparar" "DESTINO: ajeno.conf dos.conf uno.conf" '!retirado'

salida="$(pasa "$TEMPORAL/debian" debian)"
comprueba "segunda pasada sin cambios: no retira nada" "$salida" \
	'!retirado' "DESTINO: ajeno.conf dos.conf uno.conf"

rm "$TEMPORAL/debian/origen/dos.conf"
salida="$(pasa "$TEMPORAL/debian" debian)"
comprueba "lo quitado del proyecto se desactiva y se aparta" "$salida" \
	"retirado, porque el proyecto ya no lo trae: dos.conf" \
	"DESACTIVADOS: dos" "DESTINO: ajeno.conf uno.conf" "COPIAS: dos.conf.retirado-"

comprueba "lo que no puso el proyecto no se toca" "$salida" \
	"ajeno.conf" '!DESACTIVADOS: ajeno' '!COPIAS: ajeno'

prepara "$TEMPORAL/red-hat"
pasa "$TEMPORAL/red-hat" red-hat >/dev/null
rm "$TEMPORAL/red-hat/origen/uno.conf"
salida="$(pasa "$TEMPORAL/red-hat" red-hat)"
comprueba "familia Red Hat: se aparta sin orden de desactivar" "$salida" \
	"retirado, porque el proyecto ya no lo trae: uno.conf" \
	"DESACTIVADOS: " '!DESACTIVADOS: uno' "DESTINO: ajeno.conf dos.conf"

# ---------------------------------------------------------------------------
# El certificado
# ---------------------------------------------------------------------------

# Escribe el estado de un certificado segun la funcion del proyecto.
#
# $1 — la ruta del certificado.
estado() {
	/bin/bash -c '
		source "'"$RAIZ"'/biblioteca/aviso.sh"
		source "'"$RAIZ"'/biblioteca/cifrado.sh"
		estado_del_certificado "'"$1"'"
	' 2>&1
}

# Genera un certificado con los dias de validez que se le digan.
#
# $1 — la ruta del certificado.
# $2 — dias de validez.
certificado_de() {
	openssl req -x509 -nodes -days "$2" -newkey rsa:2048 \
		-keyout "$1.key" -out "$1" -subj "/CN=prueba" >/dev/null 2>&1
}

mkdir -p "$TEMPORAL/certificados"
certificado_de "$TEMPORAL/certificados/bueno.crt" 365
certificado_de "$TEMPORAL/certificados/al-caducar.crt" 10
printf 'esto no es un certificado\n' > "$TEMPORAL/certificados/roto.crt"

comprueba "certificado que falta" "$(estado "$TEMPORAL/certificados/no-esta.crt")" "falta"
comprueba "certificado de un año: vale" "$(estado "$TEMPORAL/certificados/bueno.crt")" "vale"
comprueba "certificado que caduca dentro del margen" \
	"$(estado "$TEMPORAL/certificados/al-caducar.crt")" "caduca"
comprueba "certificado ilegible: no se confunde con caducado" \
	"$(estado "$TEMPORAL/certificados/roto.crt")" "ilegible" '!caduca'

# ---------------------------------------------------------------------------
# El resultado
# ---------------------------------------------------------------------------

printf '\n  %s casos correctos, %s fallidos\n\n' "$correctos" "$fallidos"
(( fallidos == 0 ))
