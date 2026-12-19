#!/bin/bash
#
# entorno.sh — donde esta cada cosa en esta maquina, y como se llama aqui.
#
# RESPONSABILIDAD: reunir en un sitio todo lo que cambia de una maquina a otra,
# para que ningun otro modulo tenga que preguntarselo. Quien carga este modulo
# se encuentra el entorno resuelto.
#
# NO SE SUPONE LA DISTRIBUCION, SE AVERIGUA. Un guion atado a la distribucion
# en la que se escribio sirve en el aula y no en el trabajo de quien lo recibe.
# Las directivas de Apache son iguales en todas partes; las rutas no.
#
# EL NOMBRE DEL GESTOR DE PAQUETES SE GUARDA, no se vuelve a averiguar donde
# se necesite. Es el dato con el que se reconoce la familia, asi que esta aqui
# de todos modos; dejarlo escrito ahorra que cada modulo que instale algo
# repita la misma pregunta y pueda contestarsela distinto.
#
# SE AVERIGUA POR EL GESTOR DE PAQUETES, NO POR LAS CARPETAS DE APACHE. Mirar
# si existe /etc/apache2 parece equivalente y no lo es: esa carpeta la crea el
# paquete, asi que en un nodo recien montado —que es el estado en el que esta
# el laboratorio la primera vez que se pasa el guion— no existe ninguna de las
# dos y el guion abortaria antes de llegar a instalar Apache, que es una de las
# cosas que hace. El gestor de paquetes, en cambio, esta en la maquina desde
# que se instalo el sistema.

[[ -n "${BIBLIOTECA_ENTORNO:-}" ]] && return 0
readonly BIBLIOTECA_ENTORNO="cargado"

# ---------------------------------------------------------------------------
# El proyecto
# ---------------------------------------------------------------------------

# LA RAIZ SE DEDUCE DE DONDE ESTA ESTE FICHERO, no del directorio desde el que
# se ejecuta nada. Asi el proyecto se puede llamar desde cualquier sitio y
# desde cualquier guion de la carpeta de herramientas.
readonly RAIZ_DEL_PROYECTO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly FICHERO_DE_NODOS="$RAIZ_DEL_PROYECTO/nodos.conf"
readonly CARPETA_DE_CONFIGURACION_PROPIA="$RAIZ_DEL_PROYECTO/configuracion"
readonly FICHERO_DE_EQUIVALENCIAS="$RAIZ_DEL_PROYECTO/equivalencias-de-nombres.txt"
readonly NODOS_VALIDOS=("nodo-a" "nodo-b")

# Carpetas de trabajo del laboratorio.
#
# VAN COLGADAS DEL NOMBRE DEL NODO porque una de las tres vias de montar el
# laboratorio es tener los dos nodos en la misma maquina. Con una ruta fija,
# esa via dejaria a los dos nodos compartiendo carpeta sin que nadie se
# enterara.
readonly RAIZ_DEL_LABORATORIO="/opt/laboratorio"

# ---------------------------------------------------------------------------
# La maquina
# ---------------------------------------------------------------------------

if command -v apt-get >/dev/null 2>&1; then
	readonly FAMILIA="debian"
	readonly GESTOR_DE_PAQUETES="apt-get"
	readonly PAQUETE_DE_APACHE="apache2"
	readonly SERVICIO_DE_APACHE="apache2"
	readonly CARPETA_DE_CONFIGURACION="/etc/apache2"
	readonly CARPETA_DE_DISPONIBLES="/etc/apache2/conf-available"
	readonly CARPETA_DE_SITIOS="/etc/apache2/sites-available"
	readonly CARPETA_DE_REGISTROS="/var/log/apache2"
elif command -v dnf >/dev/null 2>&1 || command -v yum >/dev/null 2>&1; then
	readonly FAMILIA="red-hat"
	# EL GESTOR CONCRETO TAMBIEN SE AVERIGUA, porque dentro de esta familia hay
	# dos: dnf en todo lo moderno y yum en las versiones que siguen en
	# produccion. Las dos entienden la misma orden de instalar, asi que lo unico
	# que cambia es el nombre, y por eso cabe en una variable.
	if command -v dnf >/dev/null 2>&1; then
		readonly GESTOR_DE_PAQUETES="dnf"
	else
		readonly GESTOR_DE_PAQUETES="yum"
	fi
	readonly PAQUETE_DE_APACHE="httpd"
	readonly SERVICIO_DE_APACHE="httpd"
	readonly CARPETA_DE_CONFIGURACION="/etc/httpd"
	# En esta familia no hay disponibles y activos: lo que esta en conf.d esta
	# activo. Se usa la misma variable para que el resto del proyecto no cambie.
	readonly CARPETA_DE_DISPONIBLES="/etc/httpd/conf.d"
	# En esta familia los sitios tampoco tienen carpeta propia: van en conf.d.
	readonly CARPETA_DE_SITIOS="/etc/httpd/conf.d"
	readonly CARPETA_DE_REGISTROS="/var/log/httpd"
else
	printf '\n  ERROR: no reconozco esta distribucion: no hay ni apt-get ni dnf.\n\n' >&2
	exit 1
fi

# El fichero de claves de la zona privada. FUERA DE LO QUE EL SERVIDOR PUBLICA,
# en la carpeta de configuracion de cada familia. Lo crea cifrado.sh y lo lee
# zona-privada.conf, que lo recibe por la variable que escribe configuracion.sh:
# por eso esta aqui y no repetido en los dos sitios.
readonly FICHERO_DE_CLAVES="$CARPETA_DE_CONFIGURACION/claves-intranet"
