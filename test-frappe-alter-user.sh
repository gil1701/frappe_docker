#!/usr/bin/env bash
set -euo pipefail
umask 077

DB="frappe-test-db-1"
CONFIG="$HOME/frappe_docker/.mariadb-test-root.cnf"
USER_TEST="frappe_repair_test_$$"
OLD_PASS=$(openssl rand -hex 16)
NEW_PASS=$(openssl rand -hex 16)

if [[ ! -r "$CONFIG" ]]; then
    echo "ERROR: Archivo administrativo no disponible."
    exit 1
fi

# Un solo proceso dentro del contenedor administra las credenciales
# y ejecuta las consultas. El archivo temporal se elimina al salir.
echo "===== PRUEBA REVERSIBLE ====="
echo "Contenedor: $DB"
echo "Usuario temporal: $USER_TEST"

docker exec -i \
    -e TEST_USER="$USER_TEST" \
    -e OLD_PASS="$OLD_PASS" \
    -e NEW_PASS="$NEW_PASS" \
    "$DB" sh -c '
set -eu
umask 077

config=$(mktemp /tmp/frappe-auth.XXXXXX)
created=0

cleanup() {
    status=$?
    trap - EXIT HUP INT TERM

    if [ "$created" -eq 1 ]; then
        mariadb --defaults-extra-file="$config" \
            -e "DROP USER IF EXISTS '\''$TEST_USER'\''@'\''%'\'';" \
            || status=1
    fi

    rm -f "$config"
    exit "$status"
}

trap cleanup EXIT
trap "exit 129" HUP
trap "exit 130" INT
trap "exit 143" TERM

cat > "$config"

echo "1. Creando usuario temporal..."

created=1

mariadb --defaults-extra-file="$config" \
    -e "CREATE USER '\''$TEST_USER'\''@'\''%'\''
        IDENTIFIED BY '\''$OLD_PASS'\'';"

echo "2. Cambiando contraseña..."

mariadb --defaults-extra-file="$config" \
    -e "ALTER USER '\''$TEST_USER'\''@'\''%'\''
        IDENTIFIED BY '\''$NEW_PASS'\'';"

echo "3. Verificando contraseña nueva..."

MYSQL_PWD="$NEW_PASS" mariadb \
    --no-defaults \
    -h 127.0.0.1 \
    -u "$TEST_USER" \
    -e "SELECT CURRENT_USER();"

echo "4. Verificando rechazo de contraseña anterior..."

if MYSQL_PWD="$OLD_PASS" mariadb \
    --no-defaults \
    -h 127.0.0.1 \
    -u "$TEST_USER" \
    -e "SELECT 1;" >/dev/null 2>&1; then

    echo "ERROR: La contraseña anterior sigue funcionando."
    exit 1
fi

echo "OK: Contraseña anterior rechazada."
echo "PRUEBA EXITOSA."
' < "$CONFIG"
