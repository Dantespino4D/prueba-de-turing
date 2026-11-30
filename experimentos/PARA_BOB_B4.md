Lee experimentos/INSTRUCCIONES_BOB.md (reglas del bloque B) y haz SOLO la tarea B4
(huella del prompt y parametros en el JSON). Es la ultima tarea de codigo antes de
congelar, asi que el cambio debe ser minimo y no debe alterar ningun flujo.

Que agregar al JSON de cada sesion (en SessionData.to_dict, app/session.py):
- system_prompt_sha1: los primeros 8 caracteres del SHA-1 del prompt que REALMENTE
  se manda al modelo, es decir config.system_prompt (ya sin lineas de comentario y
  sin espacios al inicio/final), NO el archivo crudo system_prompt.txt.
- system_prompt_chars: len(config.system_prompt).
- params: un objeto con estos valores, tomados de la config cargada:
    temperature, top_k, top_p, repeat_penalty, max_tokens,      (rkllm)
    filter_max_words, human_max_wait, human_timeout_fallback    (timing)
  Deben ser los valores realmente usados, incluidos los defaults cuando la clave no
  esta en el YAML (p.ej. filter_max_words no aparece en config.production.yaml y vale 18).
  La config se carga una sola vez al arrancar, asi que leerla al guardar es correcto.

Reglas:
- No borres ni renombres campos existentes (temperature, model_name,
  system_prompt_name se quedan como estan). Solo agrega.
- No guardes secretos: nada de panel_password, secret_key, base_url ni URLs.
- No toques el flujo de guardado, el nombre del archivo, after_vote ni el abandono.
- Compatible hacia atras: los JSON viejos deben seguir leyendose igual.

Prueba con mock_rkllm (127.0.0.1:8081) y un config de prueba en
experimentos/tests_b3/ (puedes reutilizar config.test_b3.yaml), en un puerto que NO
sea 8100 ni 8085. Verifica:
1. Se crea el JSON de una sesion y contiene system_prompt_sha1, system_prompt_chars
   y params con las 8 claves y sus valores.
2. El sha1 coincide con:
   python3 -c "from app.config import config; import hashlib; print(hashlib.sha1(config.system_prompt.encode()).hexdigest()[:8])"
   y system_prompt_chars coincide con len(config.system_prompt).
3. El JSON no contiene "panel_password", "secret_key" ni "base_url".
4. Un voto normal sigue guardando el mismo archivo y el mismo historial que antes.

No reconstruyas la imagen, no reinicies nada, no toques system_prompt.txt,
config.production.yaml ni el puerto 8085.

Entregame un resumen de maximo 15 lineas:
- archivos tocados y el cambio exacto,
- evidencia de los 4 puntos de prueba (fragmento del JSON y valores),
- que no pudiste verificar.
