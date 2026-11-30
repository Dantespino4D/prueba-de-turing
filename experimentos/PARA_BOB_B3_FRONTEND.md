Lee experimentos/INSTRUCCIONES_BOB.md (reglas del bloque B) y haz SOLO este ajuste.
Es el ultimo cambio de B3 antes de desplegar.

Problema: si el profesor pierde la conexion mas de 90 s, la sesion se guarda como
"abandono" y el estado pasa a FINISHED. Si reconecta, el servidor le manda state
"finished", pero static/professor.js (aprox. linea 186) solo espera un mensaje "result"
que nunca llega en un abandono. Resultado: el profesor se queda en una pantalla vacia,
sin votar y sin salida.

Tarea:
1. Lee static/professor.js y el handler de websocket de app/main.py que envia el estado
   al reconectar. No cambies nada aun.
2. Haz el cambio MINIMO para que una sesion que ya esta FINISHED por abandono no deje
   al profesor en pantalla vacia. Opciones aceptables (elige la mas pequena y justificala):
   a) al reconectar con sesion en abandono, mostrar una pantalla de cierre con un texto
      neutro ("La sesion termino. Gracias.") y no pedir voto ni mensajes;
   b) o mostrar la pantalla de voto (state "voting") solo para ese caso.
   Regla: el profesor NO debe ver nada que indique si la respuesta fue humana o IA.
   Regla: no cambies el flujo normal (voto, resultado, reconexion durante la sesion).
3. Prueba:
   - Escenario D: desconectar el profesor, esperar 95 s (o el timer parchado en el test),
     reconectar. Verifica que el profesor recibe el estado de cierre o de voto y que no
     puede enviar mensajes.
   - Escenario E: sesion normal (voto y resultado) sigue funcionando igual.
   Usa el mock (127.0.0.1:8081) y el config de experimentos/tests_b3/ en un puerto que
   no sea 8100 ni 8085. Si no puedes probar el navegador, dilo y describe como
   verificaste el JavaScript.
4. No reconstruyas la imagen, no reinicies nada, no toques system_prompt.txt,
   config.production.yaml ni el puerto 8085.

Entregame un resumen de maximo 15 lineas:
- archivos tocados y la opcion elegida (a o b) con su justificacion,
- resultado de D y E con evidencia,
- que no pudiste verificar.
