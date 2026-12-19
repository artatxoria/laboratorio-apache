#!/bin/bash
#
# prueba_los_dominios.sh — banco de pruebas de los nombres: el certificado que
# los cubre y los sitios que los atienden, delante y detras.
#
# QUE PRUEBA. Cuatro correcciones del 19/12/2026 (decisiones 32 a 35):
#
#   · que el certificado se genere con todos los nombres de los sitios
#     cifrados, leidos de los sitios, y que uno al que le falte alguno se de
#     por malo aunque no haya caducado;
#   · que haya sitio por omision en el 80 y en el 443, y que se lea el primero;
#   · que cada nombre que se reparte tenga su sitio detras, y que el nombre
#     viaje hasta alli;
#   · que detras se crea la direccion del cliente que pase cualquiera de los
#     nodos, porque cualquiera de ellos puede repartir.
#
# LO QUE NO DEMUESTRA. Que Apache elija bien el sitio, ni que el navegador
# acepte el certificado: eso se midio en contenedores con Apache de verdad, y
# esta contado en las decisiones.
#
# Uso:    bash pruebas/prueba_los_dominios.sh
# Devuelve 0 si pasan todos los casos, y 1 si falla alguno.

# SIN «set -e», como los otros bancos.
set -uo pipefail

readonly RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly SITIOS="$RAIZ/configuracion/sitios"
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

# Ejecuta una orden con los modulos de aviso y de cifrado cargados.
#
# $1 — la orden, como texto.
con_cifrado() {
	/bin/bash -c '
		source "'"$RAIZ"'/biblioteca/aviso.sh"
		source "'"$RAIZ"'/biblioteca/cifrado.sh"
		'"$1"'
	' 2>&1
}

# Genera un certificado de prueba.
#
# $1 — la ruta del certificado.
# $2 — los nombres alternativos, como los pide openssl, o vacio para ninguno.
certificado_de() {
	local -a extra=()
	[[ -n "$2" ]] && extra=(-addext "subjectAltName=$2")
	openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
		-keyout "$1.key" -out "$1" -subj "/CN=intranet.test" "${extra[@]}" >/dev/null 2>&1
}

# ---------------------------------------------------------------------------
# El certificado
# ---------------------------------------------------------------------------

readonly NOMBRES="intranet.test www.intranet.test docs.intranet.test"

comprueba "los nombres salen de los sitios cifrados, sin el de omision" \
	"[$(con_cifrado "nombres_del_certificado '$SITIOS'")]" \
	"[$NOMBRES]" '!omision.invalid'

certificado_de "$TEMPORAL/solo-cn.crt" ""
certificado_de "$TEMPORAL/todos.crt" "DNS:intranet.test,DNS:www.intranet.test,DNS:docs.intranet.test"
certificado_de "$TEMPORAL/sin-docs.crt" "DNS:intranet.test,DNS:www.intranet.test"
certificado_de "$TEMPORAL/solo-docs.crt" "DNS:docs.intranet.test"

comprueba "el de antes, con el nombre solo en el CN: le faltan nombres" \
	"$(con_cifrado "estado_del_certificado '$TEMPORAL/solo-cn.crt' $NOMBRES")" "nombres"
comprueba "con los tres nombres: vale" \
	"$(con_cifrado "estado_del_certificado '$TEMPORAL/todos.crt' $NOMBRES")" "vale"
comprueba "sin docs.intranet.test: le faltan nombres" \
	"$(con_cifrado "estado_del_certificado '$TEMPORAL/sin-docs.crt' $NOMBRES")" "nombres"
comprueba "docs.intranet.test no hace pasar por presente a intranet.test" \
	"$(con_cifrado "estado_del_certificado '$TEMPORAL/solo-docs.crt' intranet.test")" "nombres"

con_cifrado "genera_el_certificado '$TEMPORAL/nuevo.key' '$TEMPORAL/nuevo.crt' $NOMBRES" >/dev/null
comprueba "el que genera el guion lleva los tres nombres y vale" \
	"$(con_cifrado "estado_del_certificado '$TEMPORAL/nuevo.crt' $NOMBRES")
$(openssl x509 -noout -subject -in "$TEMPORAL/nuevo.crt" 2>&1)" \
	"vale" "CN = intranet.test"

# ---------------------------------------------------------------------------
# Los sitios
# ---------------------------------------------------------------------------

comprueba "el sitio por omision se lee el primero" \
	"$(ls "$SITIOS" | head -1)" "000-omision.conf"
comprueba "hay sitio por omision en el 80 y en el 443" \
	"$(grep -i '<VirtualHost' "$SITIOS/000-omision.conf")" "*:80>" "*:443>"

# Los nombres que atienden detras, en el 8080.
detras="$(awk 'tolower($1) == "servername" || tolower($1) == "serveralias" {
		for (i = 2; i <= NF; i++) printf " %s ", $i }' "$SITIOS/030-backend.conf")"

for sitio in "$SITIOS"/*-ssl.conf; do
	grep -qi '^[[:space:]]*ProxyPass[[:space:]]' "$sitio" || continue
	nombre="$(basename "$sitio")"
	comprueba "$nombre pasa el nombre a los de detras" \
		"$(grep -i 'ProxyPreserveHost' "$sitio")" "ProxyPreserveHost On"
	faltan=""
	for n in $(con_cifrado "nombres_del_certificado '$SITIOS'"); do
		grep -qiE "^[[:space:]]*Server(Name|Alias)[[:space:]].*[[:space:]]$n([[:space:]]|$)" "$sitio" \
			&& [[ "$detras" != *" $n "* ]] && faltan+=" $n"
	done
	comprueba "$nombre: cada nombre que reparte tiene su sitio detras" "[${faltan# }]" "[]"
done

# Los nodos que pueden repartir, segun nodos.conf: sus direcciones.
nodos="$(awk '$1 ~ /^nodo-/ {print $2}' "$RAIZ/nodos.conf")"
lineas="$(grep -i 'RemoteIPInternalProxy' "$SITIOS/030-backend.conf")"
sin_nodos=""
while read -r linea; do
	for ip in $nodos; do
		[[ " $linea " == *" $ip "* ]] || sin_nodos+=" $ip"
	done
done <<< "$lineas"
comprueba "detras se fia de todos los nodos, en cada sitio del 8080" \
	"[$(grep -ci '<VirtualHost \*:8080>' "$SITIOS/030-backend.conf") sitios, faltan:${sin_nodos}]" \
	"[$(wc -l <<< "$lineas") sitios, faltan:]"

# ---------------------------------------------------------------------------
# El resultado
# ---------------------------------------------------------------------------

printf '\n  %s casos correctos, %s fallidos\n\n' "$correctos" "$fallidos"
(( fallidos == 0 ))
