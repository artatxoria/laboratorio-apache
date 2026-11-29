#!/bin/bash
#
# replica.sh — copia carpetas de este nodo al otro, ajustando los nombres.
#
# PARA QUÉ. Casi todo lo que se monta en el curso se monta primero en un nodo
# y después tiene que estar igual en el otro. Hacerlo a mano son varias
# órdenes, y la que se olvida siempre es la de cambiar el nombre del nodo
# dentro de los ficheros: se copia la configuración de nodo-a tal cual y el
# nodo-b acaba sirviendo con el nombre de su compañero.
#
# QUÉ HACE. Copia lo que se le diga —por omisión, la carpeta del proyecto— al
# otro nodo, y por el camino sustituye el nombre de esta máquina por el de la
# otra dentro de los ficheros de texto.
#
# NO TOCA NADA DE ESTE NODO. La sustitución se hace sobre una copia temporal,
# nunca sobre tus ficheros. Si algo sale mal, aquí no ha cambiado nada.
#
# NO HACEN FALTA CLAVES SSH. Te pedirá la contraseña del otro nodo, y te la
# pedirá UNA SOLA VEZ aunque copies varias carpetas: lo primero que hace es
# abrir una conexión que después reutiliza. Si tienes claves puestas, mejor,
# porque entonces no pregunta nada.
#
# HAY FICHEROS QUE NO SE RENOMBRAN, Y ES A PROPÓSITO: los que declaran los dos
# nodos a la vez. En «nodos.conf» y en las equivalencias de nombres están los
# dos porque tienen que estar, y cambiar uno por otro los dejaría nombrando
# dos veces la misma máquina. Se copian tal cual y el guion lo dice.
#
# LO QUE NO ES: no sincroniza ni compara. Copia encima de lo que haya en el
# destino, y lo que esté allí y no aquí se queda donde está.
#
# SÓLO CARPETAS TUYAS. Copia con tu usuario, así que sirve para lo que está en
# tu carpeta personal. Para llevar algo a una carpeta del sistema —la carpeta
# publicada, por ejemplo— esto lo deja en tu casa del otro nodo y desde allí lo
# mueves con privilegios, que es justo la línea que el guion no puede dar por
# ti sin pedirte la contraseña por una conexión.
#
# Uso:    ./replica.sh                      la carpeta del proyecto, a nodo-b
#         ./replica.sh nodo-a               al revés, si lo lanzas desde nodo-b
#         ./replica.sh nodo-b ~/intranet /var/www/html
#         ./replica.sh --en-seco            dice lo que haría y no copia
#         ./replica.sh --sin-renombrar      copia sin tocar los nombres

set -euo pipefail

# ---------------------------------------------------------------------------
# Constantes
# ---------------------------------------------------------------------------

#: A dónde se copia si no se dice otra cosa.
readonly DESTINO_POR_OMISION="nodo-b"

#: Qué se copia si no se dice otra cosa: el proyecto entero.
#:
#: SE DEDUCE DE DONDE ESTÁ ESTE GUION, no de una ruta fija. Así el proyecto se
#: puede tener en cualquier carpeta y esto sigue copiando lo que hay que copiar.
readonly CARPETAS_POR_OMISION=("$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)")

# LOS FICHEROS QUE DECLARAN LOS DOS NODOS NO SE RENOMBRAN. Ahí los dos nombres
# son datos, no una referencia a la máquina donde se está.
#
# Y ESTE MISMO GUION TAMPOCO, que si no se estropea al viajar: sus ejemplos de
# uso nombran los dos nodos, y renombrados dirían que se copia de un nodo a sí
# mismo. Sale en la lista porque la carpeta del proyecto se copia entera, y
# este guion está dentro.
readonly SIN_RENOMBRAR=("nodos.conf" "equivalencias-de-nombres.txt" "replica.sh")

#: Extensiones que se consideran texto y por tanto se revisan.
readonly EXTENSIONES_DE_TEXTO=("conf" "sh" "txt" "html" "md" "cfg" "service")

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

EN_SECO=0
RENOMBRAR=1

#: Socket de la conexión compartida con el otro nodo. Vacío si no hay.
CONEXION=""

#: Opciones que se le pasan a ssh y a scp para que usen esa conexión.
OPCIONES_DE_CONEXION=()

#: El nodo con el que se está hablando. Lo necesita el cierre de la conexión.
DESTINO_ACTUAL=""

# ---------------------------------------------------------------------------
# Funciones
# ---------------------------------------------------------------------------

# Los avisos son del proyecto, no de este guion: viven en biblioteca/aviso.sh y
# los comparten los cuatro. Estaban escritos cuatro veces, una en cada uno.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../biblioteca" && pwd)/aviso.sh"

# Dice si un fichero es de los que se revisan para renombrar.
#
# Se decide por la extensión y no por el contenido, que es lo sencillo y lo
# previsible: así se sabe de antemano qué va a mirar y qué no.
#
# $1 — la ruta del fichero.
es_de_texto() {
	local nombre extension
	nombre="$(basename "$1")"
	extension="${nombre##*.}"

	for permitida in "${EXTENSIONES_DE_TEXTO[@]}"; do
		[[ "$extension" == "$permitida" ]] && return 0
	done
	return 1
}

# Dice si un fichero está en la lista de los que no se renombran.
#
# $1 — la ruta del fichero.
esta_protegido() {
	local nombre
	nombre="$(basename "$1")"

	for protegido in "${SIN_RENOMBRAR[@]}"; do
		[[ "$nombre" == "$protegido" ]] && return 0
	done
	return 1
}

# Abre una conexión con el otro nodo que después reutiliza todo el guion.
#
# LA CONTRASEÑA SE TECLEA UNA SOLA VEZ, Y DE ESO VA ESTA FUNCIÓN. El guion
# habla con el otro nodo varias veces —una para crear la carpeta y otra por
# cada carpeta que copia—, y cada una pediría la suya. Con una conexión
# compartida se abre un túnel al principio y las demás van por dentro.
#
# NO HACE FALTA TENER CLAVES PUESTAS: si las hay, no pregunta nada; si no,
# pregunta aquí y sólo aquí.
#
# SE ABRE ANTES DE COPIAR NADA porque con varias carpetas la copia se quedaría
# a medias: unas puestas y otras no, que es el peor sitio donde dejar las
# cosas. Si el otro nodo no contesta, esto falla antes de tocar nada.
#
# $1 — el nombre del nodo de destino.
abre_la_conexion() {
	local destino="$1"

	CONEXION="$(mktemp -u "${TMPDIR:-/tmp}/replica-conexion-XXXXXX")"

	echo "  Conectando con «$destino». Si pide contrasena, es la de ese nodo."
	echo

	# SI NO SE PUEDE COMPARTIR LA CONEXIÓN, NO SE ABORTA. La multiplexación
	# puede estar desactivada en el otro nodo; entonces se sigue sin ella y lo
	# único que pasa es que la contraseña se pide una vez por orden.
	if ssh -o ControlMaster=yes -o ControlPath="$CONEXION" \
	       -o ControlPersist=120 -N -f "$destino" 2>/dev/null; then
		OPCIONES_DE_CONEXION=(-o "ControlPath=$CONEXION")
		informa "conexion abierta: ya no vuelve a pedirla"
		return 0
	fi

	CONEXION=""
	OPCIONES_DE_CONEXION=()

	# Sin conexión compartida hay que comprobar igual que el nodo contesta,
	# porque si no el fallo aparecería a mitad de la copia.
	if ssh -o ConnectTimeout=10 "$destino" true; then
		informa "no he podido compartir la conexion: la contrasena se pedira varias veces"
		return 0
	fi

	echo >&2
	echo "  ERROR: no consigo entrar en «$destino»." >&2
	echo >&2
	echo "  Comprueba dos cosas, en este orden:" >&2
	echo "    1. Que la otra maquina esta encendida." >&2
	echo "    2. Que su nombre se resuelve desde aqui:  ping -c1 $destino" >&2
	echo >&2
	echo "  Si tu laboratorio son contenedores y no maquinas, ahi no hay SSH:" >&2
	echo "  la copia se hace desde tu PC con dos ordenes de docker, una para" >&2
	echo "  sacar y otra para meter." >&2
	echo >&2
	exit 1
}

# Cierra la conexión compartida, si se llegó a abrir.
#
# VA EN UNA TRAMPA DE SALIDA para que se cierre también cuando el guion
# termina mal: un túnel abierto que nadie cierra se queda dos minutos en pie
# y desconcierta a quien mire las conexiones de la máquina.
cierra_la_conexion() {
	[[ -n "$CONEXION" ]] || return 0
	ssh -o ControlPath="$CONEXION" -O exit "$DESTINO_ACTUAL" 2>/dev/null || true
	CONEXION=""
}

# Sustituye el nombre del nodo dentro de los ficheros de una carpeta temporal.
#
# $1 — la carpeta temporal donde está la copia.
# $2 — el nombre que se busca.
# $3 — el nombre que se pone.
renombra_los_nodos() {
	local carpeta="$1" origen="$2" destino="$3"
	local fichero cuantas

	while IFS= read -r -d '' fichero; do
		es_de_texto "$fichero" || continue

		# LOS LIMITES DE PALABRA NO SOBRAN: sin ellos, un nombre que empiece
		# igual que el del nodo —nodo-abc— se cambiaria tambien, a medias.
		cuantas="$(grep -c "\\b$origen\\b" "$fichero" 2>/dev/null || true)"
		[[ "$cuantas" -gt 0 ]] || continue

		if esta_protegido "$fichero"; then
			informa "$(basename "$fichero"): $cuantas mencion(es), SIN TOCAR (aqui los dos nombres son a proposito)"
			continue
		fi

		if ((EN_SECO)); then
			informa "$(basename "$fichero"): cambiaria $cuantas mencion(es) de $origen por $destino"
			continue
		fi

		sed -i "s/\\b$origen\\b/$destino/g" "$fichero"
		informa "$(basename "$fichero"): $cuantas mencion(es) de $origen -> $destino"
	done < <(find "$carpeta" -type f -print0)
}

# Copia una carpeta al otro nodo, renombrando por el camino si toca.
#
# $1 — la carpeta de este nodo.
# $2 — el nombre del nodo de destino.
copia_una_carpeta() {
	local carpeta="$1" destino="$2"
	local temporal padre

	[[ -d "$carpeta" ]] || aborta "no existe la carpeta: $carpeta"

	# La carpeta padre tiene que existir en el otro lado; scp no la crea.
	padre="$(dirname "$carpeta")"

	echo
	echo "  $carpeta  ->  $destino:$padre/"

	# SE TRABAJA SOBRE UNA COPIA. El original de este nodo no se toca ni
	# aunque la sustitucion saliera mal. En seco se hace igual, porque es la
	# unica forma de contar de verdad lo que cambiaria.
	temporal="$(mktemp -d)"
	cp -a "$carpeta" "$temporal/"

	if ((RENOMBRAR)); then
		renombra_los_nodos "$temporal" "$(hostname)" "$destino"
	fi

	if ((EN_SECO)); then
		rm -rf "$temporal"
		informa "en seco: no se ha copiado nada"
		return 0
	fi

	ssh "${OPCIONES_DE_CONEXION[@]}" "$destino" "mkdir -p '$padre'"
	scp "${OPCIONES_DE_CONEXION[@]}" -q -r -p \
		"$temporal/$(basename "$carpeta")" "$destino:$padre/"
	rm -rf "$temporal"

	informa "copiada"
}

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------

main() {
	local destino="" carpetas=()

	# Las opciones pueden ir en cualquier sitio; lo que no empieza por dos
	# guiones es el destino primero y las carpetas despues.
	for argumento in "$@"; do
		case "$argumento" in
			--en-seco)        EN_SECO=1 ;;
			--sin-renombrar)  RENOMBRAR=0 ;;
			--*)              aborta "no conozco la opcion $argumento" ;;
			*)
				if [[ -z "$destino" ]]; then
					destino="$argumento"
				else
					carpetas+=("$argumento")
				fi
				;;
		esac
	done

	[[ -n "$destino" ]] || destino="$DESTINO_POR_OMISION"
	[[ ${#carpetas[@]} -gt 0 ]] || carpetas=("${CARPETAS_POR_OMISION[@]}")

	[[ "$destino" != "$(hostname)" ]] || \
		aborta "el destino es esta misma maquina ($destino): te has equivocado de nodo"

	echo
	echo "  Replicando de «$(hostname)» a «$destino»"
	((RENOMBRAR)) || echo "  (sin tocar los nombres, porque lo has pedido asi)"
	((EN_SECO))   && echo "  (en seco: no se copia nada)"
	echo

	if ! ((EN_SECO)); then
		DESTINO_ACTUAL="$destino"
		trap cierra_la_conexion EXIT
		abre_la_conexion "$destino"
	fi

	for carpeta in "${carpetas[@]}"; do
		copia_una_carpeta "$carpeta" "$destino"
	done

	echo
	echo "  Hecho. En el otro nodo queda por hacer lo que no es un fichero:"
	echo "  pasar el guion del proyecto, que es lo que instala y recarga."
	echo
	echo "      ssh $destino"
	echo "      cd ~/intranet && sudo ./inicio.sh $destino"
	echo
}

main "$@"
