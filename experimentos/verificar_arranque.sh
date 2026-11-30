#!/usr/bin/env bash
# Verificacion post-reinicio (solo lectura). Uso: bash verificar_arranque.sh
ok=0; falla=0
check() {
  if [ "$1" = "ok" ]; then echo "OK    $2"; ok=$((ok+1)); else echo "FALLA $2"; falla=$((falla+1)); fi
}

echo "Arranque: $(uptime -s)"

mountpoint -q /mnt/disco_8TB && ls /mnt/disco_8TB/historial-turing >/dev/null 2>&1 \
  && check ok "disco /mnt/disco_8TB montado y legible" || check fail "disco /mnt/disco_8TB (sin montar o sin leer)"

[ "$(systemctl is-active rkllm-server 2>/dev/null)" = "active" ] \
  && check ok "rkllm-server activo" || check fail "rkllm-server inactivo"

curl -s -m 8 http://127.0.0.1:8085/v1/models | grep -q '"id"' \
  && check ok "modelo responde en 8085" || check fail "modelo no responde en 8085"

[ "$(systemctl --user is-active turing 2>/dev/null)" = "active" ] \
  && check ok "servicio turing activo" || check fail "servicio turing inactivo"

# Version del codigo dentro del contenedor: detecta reinicios sin rebuild
# (reloadTuring en vez de rebuildTuring).
podman exec turing grep -q "_abandon_timer" /app/app/main.py 2>/dev/null \
  && podman exec turing grep -q "system_prompt_sha1" /app/app/session.py 2>/dev/null \
  && check ok "imagen con B3+B4 (abandono y huella)" \
  || check fail "imagen VIEJA: falta B3/B4 (usaste reloadTuring en vez de rebuildTuring?)"

[ "$(curl -s -o /dev/null -w '%{http_code}' -m 8 http://127.0.0.1:8100/)" = "200" ] \
  && check ok "app local (8100) responde 200" || check fail "app local (8100) no responde 200"

[ "$(curl -s -o /dev/null -w '%{http_code}' -m 10 https://turing.dantespino4d.me)" = "200" ] \
  && check ok "sitio publico responde 200" || check fail "sitio publico no responde 200"

podman exec turing grep -q "temperature: 0.4" /config/config.yaml 2>/dev/null \
  && check ok "config en vivo: temperature 0.4" || check fail "config en vivo: temperature distinto de 0.4"

podman exec turing grep -q "^  top_k: 40" /config/config.yaml 2>/dev/null \
  && check ok "config en vivo: top_k 40" || check fail "config en vivo: top_k distinto de 40"

echo
echo "Resultado: $ok ok, $falla fallas"
[ "$falla" -eq 0 ]
