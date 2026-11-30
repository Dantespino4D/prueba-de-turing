#!/usr/bin/env bash
# Arregla /etc/hosts: los dominios de dantespino4d.me apuntan a 127.0.0.1,
# porque Nginx Proxy Manager escucha en 80/443 en esta misma maquina.
# Es idempotente y deja respaldo.
#
# Uso:  sudo bash /home/dante/prueba-turing/experimentos/arreglar_hosts.sh

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Ejecuta con sudo: sudo bash $0" >&2
  exit 1
fi

HOSTS=/etc/hosts
BAK="$HOSTS.bak-$(date +%Y%m%d-%H%M%S)"

if ! grep -q "dantespino4d\.me" "$HOSTS"; then
  echo "No hay entradas de dantespino4d.me en $HOSTS; nada que hacer."
  exit 0
fi

cp -a "$HOSTS" "$BAK"
echo "Respaldo: $BAK"

# Cambia cualquier IPv4 al inicio de una linea que mencione dantespino4d.me
sed -i -E 's/^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(\s+.*dantespino4d\.me)/127.0.0.1\1/' "$HOSTS"

echo "--- lineas resultantes:"
grep -n "dantespino4d\.me" "$HOSTS"

if grep -E "^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\s+.*dantespino4d\.me" "$HOSTS" | grep -qv "^127\.0\.0\.1"; then
  echo "AVISO: quedo alguna linea con IP distinta de 127.0.0.1. Revisala a mano." >&2
  exit 2
fi

echo "Listo. Prueba:  curl -s -o /dev/null -w '%{http_code}\\n' https://turing.dantespino4d.me/"
