#!/bin/bash
#
# sitios.sh — los sitios que atiende el servidor: su contenido, su
# configuracion y quien se queda el papel de sitio por omision.
#
# RESPONSABILIDAD: que cada sitio tenga donde guardar lo que sirve antes de que
# exista la configuracion que lo publica, y que el sitio por omision sea el que
# el proyecto quiere y no el que trae la distribucion.

[[ -n "${BIBLIOTECA_SITIOS:-}" ]] && return 0
readonly BIBLIOTECA_SITIOS="cargado"

# Crea las carpetas de contenido de los tres sitios y les deja una pagina que
# se distinga de las demas.
#
# EL CONTENIDO VA ANTES QUE LA CONFIGURACION QUE LO PUBLICA. Si se activara un
# sitio cuya carpeta no existe, el servidor arrancaria igual y el fallo
# apareceria al pedir la pagina, que es el peor momento para enterarse.
#
# NO PISA UNA PAGINA QUE YA ESTE. Lo que haya puesto ahi quien use el proyecto
# es suyo; esta funcion solo garantiza que la carpeta existe y no esta vacia.
prepara_los_sitios() {
	local carpeta
	for carpeta in /srv/intranet /srv/docs-intranet /srv/omision; do
		mkdir -p "$carpeta"
		if [[ ! -f "$carpeta/index.html" ]]; then
			printf '<!doctype html><meta charset="utf-8"><title>%s</title><h1>%s</h1>\n' \
				"${carpeta##*/}" "${carpeta##*/}" > "$carpeta/index.html"
		fi
		informa "sitio preparado: $carpeta"
	done
}

# Retira el sitio por omision que trae la distribucion.
#
# POR QUE HACE FALTA: el sitio por omision es EL PRIMERO QUE EL SERVIDOR LEE en
# la carpeta de sitios activos, y esa carpeta se lee por orden alfabetico. El
# de la distribucion se llama 000-default.conf, y «default» va antes que
# «omision», asi que se lee antes que el nuestro y el papel se lo queda el.
# MIENTRAS ESTE ACTIVO, EL SITIO POR OMISION DEL PROYECTO NO LO ES, y quien
# entre por la direccion de la maquina se lleva la pagina de bienvenida de la
# distribucion. No da ningun error y no lo dice nadie.
#
# SE DESACTIVA, NO SE BORRA: el fichero se queda en la carpeta de disponibles y
# volver a activarlo es una orden. Es para eso que existe el par de carpetas.
retira_el_sitio_de_la_distribucion() {
	if [[ "$FAMILIA" != "debian" ]]; then
		# En esta familia el sitio por omision no vive en un fichero aparte: lo
		# sirve la configuracion principal, asi que no hay nada que retirar.
		informa "sin sitio de la distribucion que retirar en esta familia"
		return 0
	fi

	if a2dissite 000-default >/dev/null 2>&1; then
		informa "sitio de la distribucion retirado: 000-default"
	else
		informa "el sitio de la distribucion no estaba: nada que retirar"
	fi
	return 0
}

# Copia los ficheros de los sitios donde corresponda y los activa.
#
# EL NUMERO CON EL QUE EMPIEZA CADA FICHERO ES PARTE DEL CONTENIDO: la carpeta
# de sitios activos se lee por orden alfabetico, y el primero que el servidor
# lee es el sitio por omision. El 000 del sitio aburrido es lo UNICO que
# garantiza que ese papel le toque a el y no a la intranet.
#
# SE COPIA, NO SE ENLAZA, por lo mismo que la configuracion propia: lo que el
# servidor lee es la copia, y asi se puede comparar con el original.
#
# Y RETIRA LOS SITIOS QUE EL PROYECTO YA NO TRAE, con las dos funciones de
# configuracion.sh que lo hacen para la configuracion propia. Es la unica
# dependencia de este modulo con otro que no sea aviso o entorno.
#
# $1 — el nodo, para saber donde apuntar lo instalado y donde dejar lo retirado.
instala_los_sitios() {
	local nodo="$1"
	local origen="$CARPETA_DE_CONFIGURACION_PROPIA/sitios"
	local lista="$RAIZ_DEL_LABORATORIO/$nodo/instalados-los-sitios.txt"
	local fichero nombre

	[[ -d "$origen" ]] || aborta "no encuentro $origen"
	mkdir -p "$CARPETA_DE_SITIOS"

	retira_lo_que_ya_no_esta "$lista" "$CARPETA_DE_SITIOS" "$origen" \
		a2dissite "$RAIZ_DEL_LABORATORIO/$nodo/copias"

	for fichero in "$origen"/*.conf; do
		nombre="$(basename "$fichero")"
		cp "$fichero" "$CARPETA_DE_SITIOS/$nombre"
		if [[ "$FAMILIA" == "debian" ]]; then
			a2ensite "${nombre%.conf}" >/dev/null
		fi
		informa "sitio instalado: $nombre"
	done

	[[ "$FAMILIA" == "debian" ]] && informa "sitios activados con a2ensite"
	apunta_lo_instalado "$lista" "$origen"
	return 0
}
