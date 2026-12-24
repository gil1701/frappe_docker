#!/usr/bin/env bash
set -euo pipefail
umask 077

BASE="/home/odalis/frappe_docker"
BACKEND="frappe-test-backend-1"
DATABASE="frappe-test-db-1"
SITE="gutmer.gutitravel.com.do"
DB_USER="_3d570be6c239efc2"
CONFIG="$BASE/.mariadb-test-root.cnf"

exec 9>/tmp/frappe-db-repair-test.lock
flock -n 9 || {
    echo "Otra recuperación está en ejecución."
    exit 1
}

if [[ ! -r "$CONFIG" ]]; then
    echo "ERROR: No se puede leer la configuración administrativa."
    exit 1
fi

verificar() {
    docker exec -i "$BACKEND" bash -c \
    'cd /home/frappe/frappe-bench && ./env/bin/python -' <<'PY'
import frappe
import pymysql
import sys

try:
    frappe.init(
        site="ecf.gutitravel.com.do",
        sites_path="/home/frappe/frappe-bench/sites"
    )
    c = frappe.conf

    if c.db_name != "_3d570be6c239efc2":
        sys.exit(30)

    db = pymysql.connect(
        host=c.get("db_host") or "db",
        port=int(c.get("db_port") or 3306),
        user=c.db_name,
        password=c.db_password,
        database=c.db_name,
        connect_timeout=5
    )
    db.close()
    sys.exit(0)

except pymysql.err.OperationalError as e:
    sys.exit(10 if e.args[0] == 1045 else 20)
except Exception:
    sys.exit(30)
PY
}

echo "Sitio: $SITE"

if verificar; then
    echo "OK: La autenticación funciona. No se necesita reparación."
    exit 0
else
    ESTADO=$?
fi

if [[ "$ESTADO" -ne 10 ]]; then
    echo "ERROR: No se confirmó un fallo de autenticación 1045."
    exit 1
fi

if [[ "${1:-}" != "--repair" ]]; then
    echo "DETECTADO: Error 1045."
    echo "Modo seguro: No se modificó MariaDB."
    exit 0
fi

echo "Confirmando error de autenticación..."
sleep 10

if verificar; then
    echo "La conexión se restableció. No se necesita reparación."
    exit 0
else
    ESTADO=$?
fi

if [[ "$ESTADO" -ne 10 ]]; then
    echo "ERROR: La segunda comprobación no confirmó el error 1045."
    exit 1
fi

echo "Preparando recuperación..."

# Generar el SQL completo en memoria.
# No imprimir ni guardar contraseñas en archivos.

SQL=$(
docker exec -i "$BACKEND" bash -c \
'cd /home/frappe/frappe-bench && ./env/bin/python -' <<'PYSQL'
import json
import sys

ruta = (
    "/home/frappe/frappe-bench/sites/"
    "ecf.gutitravel.com.do/site_config.json"
)

with open(ruta) as f:
    config = json.load(f)

usuario = config.get("db_name")
password = config.get("db_password")

if usuario != "_3d570be6c239efc2":
    sys.exit("Usuario inesperado")

if not isinstance(password, str) or not password:
    sys.exit("Contraseña inválida")

password_hex = password.encode("utf-8").hex()

print(
    "SET @frappe_password = CONVERT(0x"
    + password_hex
    + " USING utf8mb4);"
)

print(
    "SET @frappe_sql = CONCAT("
    "'ALTER USER `_3d570be6c239efc2`@`%` "
    "IDENTIFIED BY ', QUOTE(@frappe_password));"
)

print("PREPARE frappe_stmt FROM @frappe_sql;")
print("EXECUTE frappe_stmt;")
print("DEALLOCATE PREPARE frappe_stmt;")
PYSQL
) || {
    echo "ERROR: No se pudo generar el SQL."
    exit 1
}

if [[ -z "$SQL" ]]; then
    echo "ERROR: SQL vacío."
    exit 1
fi

echo "SQL generado correctamente."

# Transmitir SQL sin almacenarlo en disco.
# Crear credenciales temporales protegidas.

TEMP_CONFIG=""

limpiar() {
    if [[ -n "$TEMP_CONFIG" ]]; then
        docker exec "$DATABASE" \
            docker exec "$DATABASE" rm -f "$TEMP_CONFIG" >/dev/null 2>&1 || true
    fi
}

trap limpiar EXIT INT TERM

TEMP_CONFIG=$(docker exec -i "$DATABASE" sh -c '
    set -eu
    umask 077

    archivo=$(mktemp /tmp/frappe-auth.XXXXXX)

    trap '\''rm -f "$archivo"'\'' HUP INT TERM

    cat > "$archivo"

    printf "%s\n" "$archivo"
' < "$CONFIG")

if [[ -z "$TEMP_CONFIG" ]]; then
    echo "ERROR: No se pudo crear configuración temporal."
    exit 1
fi

# Ejecutar SQL desde memoria.
printf '%s\n' "$SQL" |
docker exec -i "$DATABASE" \
mariadb --defaults-extra-file="$TEMP_CONFIG"

unset SQL

limpiar
TEMP_CONFIG=""
trap - EXIT INT TERM

echo "Verificando conexión..."

if verificar; then
    echo "RECUPERACION EXITOSA: Autenticación restablecida."
else
    echo "ERROR: La conexión no se recuperó."
    exit 1
fi
