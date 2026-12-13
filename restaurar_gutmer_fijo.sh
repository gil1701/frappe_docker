#!/usr/bin/env bash
set -Eeuo pipefail

CONTENEDOR='frappe-backend-1'
SITIO='gutmer.gutitravel.com.do'
PREFIJO='/tmp/20261212_180045-gutmer_gutitravel_com_do'
CARPETA_ORIGEN='/mnt/d/Erpnext/backups'
NOMBRE_RESPALDO='20261212_180045-gutmer_gutitravel_com_do'

if ! sudo docker inspect -f '{{.State.Running}}' "$CONTENEDOR" 2>/dev/null | grep -qx true; then
  echo 'ERROR: el contenedor no esta en ejecucion.' >&2
  exit 1
fi

# Validar los tres archivos originales en Windows/WSL antes de comenzar.
for sufijo in database.sql.gz files.tar private-files.tar; do
  archivo="$CARPETA_ORIGEN/$NOMBRE_RESPALDO-$sufijo"
  [[ -f "$archivo" ]] || { echo "ERROR: no existe $archivo" >&2; exit 1; }
done

echo "ATENCION: se sobrescribiran la base de datos y los archivos de $SITIO."
echo 'Este script NO construye una imagen Docker; restaura el sitio ERPNext.'
read -r -p 'Escribe RESTAURAR para continuar: ' respuesta
if [[ "$respuesta" != 'RESTAURAR' ]]; then
  echo 'Operacion cancelada.'
  exit 0
fi

echo "Copiando respaldos desde $CARPETA_ORIGEN al contenedor $CONTENEDOR..."
for sufijo in database.sql.gz files.tar private-files.tar; do
  origen="$CARPETA_ORIGEN/$NOMBRE_RESPALDO-$sufijo"
  destino="$CONTENEDOR:$PREFIJO-$sufijo"
  sudo docker cp "$origen" "$destino"
done
echo 'Archivos copiados correctamente.'

sudo docker exec -it -u frappe "$CONTENEDOR" bash -c \
  "cd /home/frappe/frappe-bench && bench --site '$SITIO' restore '${PREFIJO}-database.sql.gz' --with-public-files '${PREFIJO}-files.tar' --with-private-files '${PREFIJO}-private-files.tar'"

echo 'Ejecutando bench migrate...'
sudo docker exec -it -u frappe "$CONTENEDOR" bash -c \
  "cd /home/frappe/frappe-bench && bench --site '$SITIO' migrate"

# Corregir navegacion antigua de POSNext restaurada desde el respaldo.
# Solo elimina registros llamados POSNext de estos dos DocTypes.
# No toca DocTypes de negocio ni otros Sidebars.
for tipo in "Sidebar" "Workspace Sidebar"; do
  echo "Revisando $tipo: POSNext..."
  if sudo docker exec -u frappe "$CONTENEDOR" bash -c \
    "cd /home/frappe/frappe-bench && bench --site '$SITIO' execute frappe.db.exists --args '["$tipo", "POSNext"]'" | grep -Fxq 'POSNext'; then
    echo "Eliminando $tipo antiguo de POSNext..."
    sudo docker exec -u frappe "$CONTENEDOR" bash -c \
      "cd /home/frappe/frappe-bench && bench --site '$SITIO' execute frappe.delete_doc --args '["$tipo", "POSNext"]'"
  else
    echo "No existe $tipo: POSNext; no se modifica."
  fi
done

echo 'Ejecutando bench clear-cache...'
sudo docker exec -u frappe "$CONTENEDOR" bash -c \
  "cd /home/frappe/frappe-bench && bench --site '$SITIO' clear-cache"

echo 'Restauracion, migracion, correccion de Sidebar POSNext y limpieza de cache completadas.' 
