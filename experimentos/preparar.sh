#!/usr/bin/env bash
# Prepara la carpeta experimentos/: copia las sesiones y crea los 3 prompts de prueba.
# Uso (desde ~/prueba-turing/experimentos):
#   bash preparar.sh /mnt/disco_8TB/historial-turing/version-5 /mnt/disco_8TB/historial-turing/version-6
set -eu
cd "$(dirname "$0")"
[ "$#" -ge 1 ] || { echo "Uso: bash preparar.sh CARPETA_SESIONES [CARPETA_SESIONES ...]"; exit 1; }
mkdir -p sesiones prompts resultados
n=0
for d in "$@"; do
  [ -d "$d" ] || { echo "ERROR: no existe la carpeta $d"; exit 2; }
  ls "$d" >/dev/null 2>&1 || { echo "ERROR: no puedo leer $d ($(ls "$d" 2>&1 | head -n1)). Revisa el montaje del disco."; exit 2; }
  for f in "$d"/*.json; do
    [ -e "$f" ] || continue
    [ -e "sesiones/$(basename "$f")" ] || { cp "$f" sesiones/; n=$((n+1)); }
  done
done
echo "Sesiones copiadas ahora: $n | total en sesiones/: $(ls sesiones/*.json 2>/dev/null | wc -l)"

# Duplicados: si una sesion se guardo dos veces (mismo id al final del nombre) se conserva la mas reciente
for id in $(ls sesiones/*.json 2>/dev/null | sed -n 's/.*_\([0-9a-f]\{16\}\)\.json$/\1/p' | sort | uniq -d); do
  ls sesiones/*_"$id".json | sort | head -n -1 | while read -r f; do rm "$f"; echo "Duplicado eliminado: $(basename "$f")"; done
done
echo "Sesiones finales en sesiones/: $(ls sesiones/*.json 2>/dev/null | wc -l)"

SRC="${PROMPT_SRC:-../system_prompt.txt}"
[ -f "$SRC" ] || { echo "No encuentro $SRC"; exit 2; }
cp "$SRC" prompts/actual.txt
grep -v "no digas como estas" prompts/actual.txt > prompts/sin_regla.txt || true
sed -e 's/contesta solo el dato, sin describirte con etiquetas/di tu nombre y un dato, por ejemplo donde estudias, sin describirte con etiquetas/' \
    -e 's/^Dante: dante, mucho gusto$/Dante: dante, estudio robotica en el cucei/' prompts/sin_regla.txt > prompts/presentacion.txt
cambios=$(diff prompts/sin_regla.txt prompts/presentacion.txt | grep -c '^>' || true)
echo "Lineas distintas entre sin_regla y presentacion: $cambios (esperado: 2)"
[ "$cambios" -eq 2 ] || echo "AVISO: revisa prompts/presentacion.txt a mano: no encontre las dos frases a cambiar."

# Variantes sobre los ejemplos: sin ejemplos, y con ejemplos variados (saludo, nombre, "eres una IA")
sed '/^EJEMPLOS/,$d' prompts/sin_regla.txt > prompts/sin_ejemplos.txt
sed -e 's/^Dante: hola, que tal$/Dante: hola, que tal\nOtro: buenas\nDante: q onda\nOtro: holi\nDante: hey/' \
    -e 's/^Dante: dante, mucho gusto$/Dante: dante, mucho gusto\nOtro: como te llamas?\nDante: dante, y tu?/' \
    -e 's/^Dante: no jaja, por que?$/Dante: no jaja, por que?\nOtro: eres un bot?\nDante: jaja que? no, soy dante\nOtro: seguro que eres humano?\nDante: pues si, por que lo dudas/' \
    prompts/sin_regla.txt > prompts/ejemplos_variados.txt
cv=$(diff prompts/sin_regla.txt prompts/ejemplos_variados.txt | grep -c '^>' || true)
echo "Lineas agregadas en ejemplos_variados: $cv (esperado: 10) | lineas de sin_ejemplos: $(wc -l < prompts/sin_ejemplos.txt) (sin_regla: $(wc -l < prompts/sin_regla.txt))"
[ "$cv" -eq 10 ] || echo "AVISO: revisa prompts/ejemplos_variados.txt a mano: alguna frase de los ejemplos no coincide con tu prompt."

cd ..
for linea in "experimentos/sesiones/" "experimentos/resultados/"; do
  grep -qxF "$linea" .gitignore 2>/dev/null || echo "$linea" >> .gitignore
done
echo "Listo. Siguiente: bash experimentos/correr.sh temperatura  (o pidele a Bob que lo haga)."
