# Instrucciones para Bob: experimentos y tareas de codigo

Proyecto: prueba de Turing (FastAPI) en /home/dante/prueba-turing. Si necesitas recordar el contexto, lee prompt_bob_turing.md.
Este documento tiene DOS bloques independientes (A y B). El usuario te dira cual hacer: haz SOLO ese y detente.

## REGLAS PARA TODOS LOS BLOQUES
- Trabaja solo dentro de /home/dante/prueba-turing.
- NO modifiques: system_prompt.txt, config.yaml, config.production.yaml, Containerfile, turing.container, rkllm-server.service. (flask_server.py esta fuera de tu carpeta: no lo toques.)
- NO ejecutes sudo, systemctl, podman ni docker. No reinicies servicios. No toques el servidor RKLLM (puerto 8085) salvo las peticiones que haga reproducir.py.
- Procesos largos: lanzalos SIEMPRE asi: nohup COMANDO > LOG 2>&1 < /dev/null &   y revisa el LOG con comandos cortos (por ejemplo: sleep 240; tail -n 3 LOG). Nunca un & suelto.
- Si un comando falla dos veces con el mismo error, detente y reporta. No entres en bucles.
- Lecturas cortas: no abras completos los comp_*.txt ni los JSON de sesiones; usa sed -n con rangos, grep y head.
- No inventes datos: si algo no esta claro, pregunta UNA vez.
- Al terminar, resumen de maximo 15 lineas: que hiciste, que archivos tocaste, que NO pudiste verificar.

---------------------------------------------------------------------
## BLOQUE A: experimentos con reproducir.py (no cambia el codigo de la app)
---------------------------------------------------------------------
Objetivo: medir el efecto de UNA variable por vez repitiendo ~70 mensajes reales de profesores contra el modelo.
Tu trabajo: ejecutar, tabular y PROPONER. El usuario decide. No apliques nada a produccion.

Archivos en experimentos/: reproducir.py, correr.sh, resumen.sh, preparar.sh, prompts/, sesiones/ (JSON copiados), resultados/.
Ejecuta los scripts con "bash" (no dependas del permiso de ejecucion): bash correr.sh ETAPA

Etapas (el usuario te dira cual):
1. temperatura     -> bash correr.sh temperatura
2. penalizacion    -> bash correr.sh penalizacion TEMP     (TEMP la elige el usuario)
3. calidez         -> bash correr.sh calidez TEMP
4. contexto        -> bash correr.sh contexto TEMP
5. ejemplos        -> bash correr.sh ejemplos TEMP        (prompt actual vs sin ejemplos vs ejemplos variados)

Procedimiento por etapa:
a) Verifica: curl -s http://127.0.0.1:8085/v1/models   (debe devolver un id). Si no responde, avisa y detente.
   Pregunta al usuario si hay alguna sesion de prueba en curso (el servidor atiende UNA peticion a la vez) y espera su "no".
b) Lanza: nohup bash correr.sh ETAPA [TEMP] > resultados/log_ETAPA.txt 2>&1 < /dev/null &
c) Revisa el log cada 4-5 minutos (maximo 12 revisiones). Una etapa tarda 15-30 minutos.
d) Al terminar: bash resumen.sh   (muestra solo las metricas).
e) Lee como maximo 3 fragmentos de 40 lineas del comp_ETAPA.txt para elegir ejemplos.
f) Escribe resultados/bitacora_ETAPA.md (maximo 40 lineas) con:
   - tabla de metricas,
   - 6 turnos de ejemplo (3 donde las configuraciones difieren mas, 3 de fallos tipicos),
   - tu propuesta (1-3 lineas) y la incertidumbre.
g) Detente. No lances otra etapa.

Criterios para proponer (en este orden):
1. Pocas respuestas sin sentido o inventadas (mira los ejemplos, no solo las metricas).
2. Menos respuestas enlatadas (metrica "repetidas") sin que suban los disparates.
3. Menos evasivas ("no se", "no entiendo").
4. Naturalidad: algo de contenido, no solo negaciones.
Las metricas son toscas: con ~70 respuestas, una diferencia de menos de 3 puntos es ruido; dilo asi.
Reglas de la propuesta:
- Cita las metricas en las que gana y en las que pierde la opcion que propones. Si dos metricas apuntan a opciones distintas, NO elijas: reporta empate y recomienda una lectura a ciegas.
- Estas metricas NO miden disparates ni datos inventados: no declares una opcion mejor o peor en eso sin leer ejemplos.
- Antes de lanzar, ejecuta: ls sesiones | wc -l  y avisa si hay ids repetidos (el id son los 16 caracteres antes de .json).

Limites: maximo 6 corridas de reproducir.py por sesion tuya. Si ves que necesitas mas, detente y pregunta.

---------------------------------------------------------------------
## BLOQUE B: tareas de codigo
---------------------------------------------------------------------
El usuario te dira que tareas hacer (por ejemplo "B1, B3, B4 y B5"). Hazlas en ese orden.
Reglas del bloque:
- Cambios minimos, sin refactorizar. Compatibles hacia atras con los JSON de historial que ya existen.
- NO rompas lo que ya funciona: recuperacion de historial al recargar (ambos lados), heartbeat, "tomar control", filtro de respuestas, guardado en el NAS, indicador de modelo.
- El profesor NUNCA debe recibir pistas de quien responde: ningun mensaje, campo ni texto nuevo visible para el debe distinguir IA de humano.
- Pruebas: usa mock_rkllm (python -m mock_rkllm.server --port 8081) y un config temporal propio. NO uses el modelo real ni el puerto 8085.
- NO reconstruyas la imagen ni reinicies nada. Al final entrega los comandos que el usuario debe ejecutar.
- Por tarea: cambio hecho, archivos tocados, como lo probaste y que no pudiste probar.

B1. Rafagas de mensajes del profesor
- Si el profesor manda varios mensajes seguidos, esperar una pausa (timing.burst_wait_seconds, por defecto 2.5) y generar UNA sola respuesta para toda la rafaga.
- Para la IA: unir los mensajes de la rafaga con "\n" como un solo turno de usuario en el historial que se manda al modelo. En el JSON de historial se guardan por separado, como hoy.
- Para el humano: el complice ve cada mensaje al llegar; los tiempos minimos empiezan despues de la pausa.
- No sumar la pausa al retraso de lectura: retraso efectivo = max(0, read_delay - pausa ya esperada).
- Prueba: 3 mensajes en 1 s -> una respuesta. 2 mensajes separados por 5 s -> dos respuestas.

B2. Calentamiento del modelo (opcional, haz esta al final)
- Lanzar en segundo plano una inferencia muy corta (max_tokens 5, "hola") cuando: (a) se conecta el profesor y la ultima inferencia (real o de calentamiento) fue hace mas de rkllm.warmup_idle_minutes (por defecto 8), y (b) al arrancar la app despues de que el ping al modelo sea exitoso.
- Usa el mismo lock que las respuestas reales; nunca debe aparecer en el historial ni en el JSON (solo una linea de log).
- Config rkllm.warmup_enabled, por defecto true.

B3. Una sesion = un archivo
- Cada sesion escribe UN solo archivo (nombre fijo creado al primer guardado). Los guardados posteriores sobrescriben el mismo archivo (escritura atomica: temporal + rename).
- Si el voto llega con una respuesta pendiente: esperar hasta 20 s a que termine (sin entregarla al profesor) y guardarla en el historial con after_vote: true. Guardar una sola vez.
- Si el profesor se desconecta y no vuelve en 90 s sin haber votado, guardar con end_reason "abandono".
- Prueba con el mock: voto con respuesta pendiente; recarga; reinicio de sesion.

B4. Huella del prompt y parametros en el JSON
- Agregar en el JSON de la sesion: system_prompt_sha1 (primeros 8 caracteres), system_prompt_chars, y un objeto params con temperature, top_k, top_p, repeat_penalty, max_tokens, filter_max_words, human_max_wait y human_timeout_fallback (los valores realmente usados).
- No guardar secretos (nada de contrasenas ni secret_key).

B5. Comentario opcional al votar
- En la pantalla de voto del profesor, dos campos OPCIONALES con texto neutro en espanol: "Que te hizo decidir?" (maximo 300 caracteres) y seguridad del 1 al 5. Van en la misma pantalla de voto, ANTES de la revelacion.
- Guardar como vote_comment y vote_confidence en el JSON. Si estan vacios, el flujo de voto no cambia.

B6. Diagnostico de entregas fallidas
- Cada evento entrega_fallida debe incluir: reason (tipo de excepcion o codigo de cierre), message_index y redelivered_at (hora ISO si se reenvio tras reconectar, null si no).
- Registrar en events: ws_connect y ws_disconnect (profesor y panel) con hora, codigo de cierre y los primeros 60 caracteres del user-agent.
- Verifica con un script de prueba (mock) que una respuesta generada mientras el socket del profesor esta caido se entrega UNA vez, en orden, tras reconectar. Describe lo que observaste.

B7. Cierre al llegar a 00:00
- Verifica y corrige si hace falta: al terminar el tiempo, el servidor ignora nuevos mensajes del profesor (sin llamar al modelo) y la interfaz del profesor deshabilita el campo y muestra la pantalla de voto. Describe lo que encontraste ANTES de cambiar algo.

B8. Modo balanceado (opcional, baja prioridad)
- session.mode: random (por defecto) | balanced. En balanced, elegir el rol con menos sesiones validas (no forzadas) entre las ultimas 10 guardadas; si hay empate, al azar. Nada visible cambia para el profesor ni para el panel.
- El valor por defecto debe seguir siendo random.

Al terminar el bloque B, entrega esta lista de comandos para el usuario:
  cd ~/prueba-turing && podman build -t localhost/turing:latest -f Containerfile .
  systemctl --user restart turing
  podman ps
