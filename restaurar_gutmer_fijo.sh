#!/usr/bin/env bash
set -Eeuo pipefail

CONTENEDOR='frappe-backend-1'
SITIO='gutmer.gutitravel.com.do'
PREFIJO='/tmp/20261212_180045-gutmer_gutitravel_com_do'

if ! sudo docker inspect -f '{{.State.Running}}' "$CONTENEDOR" 2>/dev/null | grep -qx true; then
  echo 'ERROR: el contenedor no esta en ejecucion.' >&2
  exit 1
fi

for archivo in "${PREFIJO}-database.sql.gz" "${PREFIJO}-files.tar" "${PREFIJO}-private-files.tar"; do
  if ! sudo docker exec "$CONTENEDOR" test -f "$archivo"; then
    echo "ERROR: falta $archivo dentro del contenedor." >&2
    echo 'Debes copiar los respaldos al contenedor antes de restaurar.' >&2
    exit 1
  fi
done

echo "ATENCION: se sobrescribiran la base de datos y los archivos de $SITIO."
echo 'Este script NO construye una imagen Docker; restaura el sitio ERPNext.'
read -r -p 'Escribe RESTAURAR para continuar: ' respuesta
if [[ "$respuesta" != 'RESTAURAR' ]]; then
  echo 'Operacion cancelada.'
  exit 0
fi

sudo docker exec -it -u frappe "$CONTENEDOR" bash -c \
  "cd /home/frappe/frappe-bench && bench --site '$SITIO' restore '${PREFIJO}-database.sql.gz' --with-public-files '${PREFIJO}-files.tar' --with-private-files '${PREFIJO}-private-files.tar'"

echo 'Ejecutando bench migrate...'
sudo docker exec -it -u frappe "$CONTENEDOR" bash -c \
  "cd /home/frappe/frappe-bench && bench --site '$SITIO' migrate"

echo 'Ejecutando bench clear-cache...'
sudo docker exec -u frappe "$CONTENEDOR" bash -c \
  "cd /home/frappe/frappe-bench && bench --site '$SITIO' clear-cache"

echo 'Restauracion, migracion y limpieza de cache completadas correctamente.' 
