#!/usr/bin/env bash

set -euo pipefail

BACKEND_CONTAINER="frappe-test-backend-1"
MARIADB_CONTAINER="frappe-test-db-1"

ROOT_USER="root"
ROOT_PASSWORD="123"

echo "Buscando sitios Frappe..."

docker exec "$BACKEND_CONTAINER" \
find /home/frappe/frappe-bench/sites \
    -name site_config.json \
    -not -path "*/assets/*" \
    -not -path "*/logs/*" |
while read -r SITE_CONFIG
do

    echo "Procesando: $SITE_CONFIG"

    DB_NAME=$(docker exec "$BACKEND_CONTAINER" \
        python3 -c "
import json
with open('$SITE_CONFIG') as f:
    print(json.load(f).get('db_name',''))
")

    DB_PASSWORD=$(docker exec "$BACKEND_CONTAINER" \
        python3 -c "
import json
with open('$SITE_CONFIG') as f:
    print(json.load(f).get('db_password',''))
")

    if [ -z "$DB_NAME" ] || [ -z "$DB_PASSWORD" ]; then
        echo "Saltando: faltan datos"
        continue
    fi

    if ! [[ "$DB_NAME" =~ ^[A-Za-z0-9_]+$ ]]; then
        echo "Nombre inválido: $DB_NAME"
        continue
    fi

    echo "Creando/actualizando usuario: $DB_NAME"

    docker exec -i "$MARIADB_CONTAINER" mariadb \
        -u"$ROOT_USER" \
        -p"$ROOT_PASSWORD" <<SQL

CREATE USER IF NOT EXISTS '$DB_NAME'@'%'
IDENTIFIED BY '$DB_PASSWORD';

ALTER USER '$DB_NAME'@'%'
IDENTIFIED BY '$DB_PASSWORD';

GRANT ALL PRIVILEGES
ON \`$DB_NAME\`.*
TO '$DB_NAME'@'%';

FLUSH PRIVILEGES;

SQL

done

echo "Finalizado."
