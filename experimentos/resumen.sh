#!/usr/bin/env bash
# Muestra SOLO las metricas de cada comparacion (para leer poco).
cd "$(dirname "$0")/resultados" 2>/dev/null || { echo "no hay resultados todavia"; exit 1; }
for f in comp_temperatura.txt comp_ejemplos.txt comp_penalizacion.txt comp_calidez.txt comp_contexto.txt; do
  if [ -f "$f" ]; then echo "=== $f"; sed -n '1,20p' "$f"; echo; fi
done
