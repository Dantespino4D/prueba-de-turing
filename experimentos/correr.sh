#!/usr/bin/env bash
# Corre UNA etapa de experimentos con reproducir.py. Uso (desde experimentos/):
#   ./correr.sh temperatura
#   ./correr.sh ejemplos 0.6         (prompt actual vs sin ejemplos vs ejemplos variados)
#   ./correr.sh penalizacion 0.6     (0.6 = la temperatura elegida en la etapa anterior)
#   ./correr.sh calidez 0.6
#   ./correr.sh contexto 0.6
# Variables opcionales: URL (http://127.0.0.1:8085), MAX_SES (12), MAX_TURNOS (70), PY (python3),
#   PROMPT_BASE (prompts/sin_regla.txt), PROMPT_PRES (prompts/presentacion.txt)
set -u
cd "$(dirname "$0")" || exit 1
PY="${PY:-python3}"
URL="${URL:-http://127.0.0.1:8085}"
MAX_SES="${MAX_SES:-12}"
MAX_TURNOS="${MAX_TURNOS:-70}"
OUT=resultados
mkdir -p "$OUT"
ETAPA="${1:-}"
TEMP="${2:-0.6}"
BASE="${PROMPT_BASE:-prompts/sin_regla.txt}"
PRES="${PROMPT_PRES:-prompts/presentacion.txt}"
FILTRO=../app/filtro_respuesta.py

ls sesiones/*.json >/dev/null 2>&1 || { echo "ERROR: no hay .json en experimentos/sesiones"; exit 2; }
curl -s -m 8 "$URL/v1/models" | grep -q '"id"' || { echo "ERROR: el servidor RKLLM no responde en $URL"; exit 2; }
[ -f "$FILTRO" ] || { echo "ERROR: no encuentro $FILTRO"; exit 2; }
[ -f "$BASE" ] || { echo "ERROR: falta $BASE"; exit 2; }

COMUN=(sesiones --url "$URL" --filtro "$FILTRO" --max-sesiones "$MAX_SES" --max-turnos "$MAX_TURNOS")
run() { "$PY" reproducir.py "${COMUN[@]}" "$@"; }

case "$ETAPA" in
  temperatura)
    run --prompt "$BASE" --top-k 40 --repeat-penalty 1.05 --max-tokens 40 \
      --config "t04:temperature=0.4" --config "t06:temperature=0.6" --config "t08:temperature=0.8" \
      -o "$OUT/comp_temperatura.txt" -j "$OUT/res_temperatura.json" ;;
  ejemplos)
    [ -f prompts/sin_ejemplos.txt ] && [ -f prompts/ejemplos_variados.txt ] || { echo "ERROR: faltan prompts de ejemplos (corre: bash preparar.sh CARPETAS)"; exit 2; }
    run --prompt "$BASE" --top-k 40 --repeat-penalty 1.05 --max-tokens 40 --temperature "$TEMP" \
      --config "actual:" --config "sin_ejemplos:prompt=prompts/sin_ejemplos.txt" --config "variados:prompt=prompts/ejemplos_variados.txt" \
      -o "$OUT/comp_ejemplos.txt" -j "$OUT/res_ejemplos.json" ;;
  penalizacion)
    run --prompt "$BASE" --top-k 40 --max-tokens 40 --temperature "$TEMP" \
      --config "rp100:repeat_penalty=1.0" --config "rp105:repeat_penalty=1.05" --config "rp110:repeat_penalty=1.1" \
      -o "$OUT/comp_penalizacion.txt" -j "$OUT/res_penalizacion.json" ;;
  calidez)
    [ -f "$PRES" ] || { echo "ERROR: falta $PRES"; exit 2; }
    run --prompt "$BASE" --top-k 40 --repeat-penalty 1.05 --max-tokens 40 --temperature "$TEMP" \
      --config "base:" --config "presentacion:prompt=$PRES" \
      -o "$OUT/comp_calidez_a.txt" -j "$OUT/res_calidez_a.json" || exit 3
    run --prompt "$BASE" --top-k 40 --repeat-penalty 1.05 --temperature "$TEMP" --max-tokens 60 --max-palabras 25 \
      --config "amplio:" -o "$OUT/comp_calidez_b.txt" -j "$OUT/res_calidez_b.json" || exit 3
    "$PY" reproducir.py --comparar "$OUT/res_calidez_a.json" "$OUT/res_calidez_b.json" -o "$OUT/comp_calidez.txt" ;;
  contexto)
    run --prompt "$BASE" --top-k 40 --repeat-penalty 1.05 --max-tokens 40 --temperature "$TEMP" \
      --historial original --config "original:" -o "$OUT/comp_ctx_a.txt" -j "$OUT/res_ctx_a.json" || exit 3
    run --prompt "$BASE" --top-k 40 --repeat-penalty 1.05 --max-tokens 40 --temperature "$TEMP" \
      --historial propio --config "propio:" -o "$OUT/comp_ctx_b.txt" -j "$OUT/res_ctx_b.json" || exit 3
    "$PY" reproducir.py --comparar "$OUT/res_ctx_a.json" "$OUT/res_ctx_b.json" -o "$OUT/comp_contexto.txt" ;;
  *) echo "Uso: ./correr.sh temperatura | ejemplos TEMP | penalizacion TEMP | calidez TEMP | contexto TEMP"; exit 1 ;;
esac
echo "Etapa $ETAPA terminada. Resultados en experimentos/$OUT/"
