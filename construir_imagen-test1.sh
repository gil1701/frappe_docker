#!/usr/bin/env bash
set -Eeuo pipefail

# Nombre y etiqueta de la imagen a construir (modifica esta variable).
IMAGEN="custom-test:develop"

# Ejecutar desde WSL. El proyecto se encuentra en ~/frappe_docker.
PROJECT_DIR="${1:-$HOME/frappe_docker}"
cd "$PROJECT_DIR" || { echo "No existe el directorio: $PROJECT_DIR" >&2; exit 1; }
[[ -f apps-1.json ]] || { echo 'Falta apps.json' >&2; exit 1; }
[[ -f images/layered/Containerfile ]] || { echo 'Falta images/layered/Containerfile' >&2; exit 1; }

# pipefail conserva el codigo de error de docker build aunque se use tee.
sudo docker build --no-cache --progress=plain \
  --build-arg=FRAPPE_PATH=https://github.com/frappe/frappe \
  --build-arg=FRAPPE_BRANCH=version-16 \
  --secret=id=apps_json,src=apps-1.json \
  --tag="$IMAGEN" \
  --file=images/layered/Containerfile . 2>&1 | tee build_error.log

echo "Imagen $IMAGEN construida correctamente."
echo "Registro: $PROJECT_DIR/build_error.log"
