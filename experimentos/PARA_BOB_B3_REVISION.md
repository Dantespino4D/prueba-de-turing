Lee experimentos/INSTRUCCIONES_BOB.md (reglas del bloque B) y luego haz SOLO esta revision de B3.
Ya escribiste el codigo de B3; ahora hay que probarlo de verdad y limpiar lo que sobra.

1. Panel: el cambio de "Profesor" por "Participante" en static/panel.html y static/panel.js
   es intencional. Dejalo tal cual. No cambies nada mas del panel.

2. config.test_b3.yaml esta suelto en la raiz del proyecto y no esta en .gitignore.
   Muevelo a experimentos/tests_b3/ (crea la carpeta) y agregalo a .gitignore.
   No lo borres: lo usaremos para repetir la prueba.

3. Prueba REAL por WebSocket (no llamadas directas a SessionManager):
   - Levanta el servidor de la app con config.test_b3.yaml apuntando al mock (127.0.0.1:8081),
     en un puerto que NO sea 8100 ni 8085. Usa nohup y revisa el log con tail.
   - Escenario A, voto con respuesta en curso: conecta profesor y panel, manda un mensaje,
     vota mientras la IA todavia genera. Revisa que el JSON tenga UN solo archivo, que la
     respuesta tardia tenga after_vote:true y que NO llegue al profesor.
   - Escenario B, abandono: conecta el profesor, desconectalo sin votar, espera 95 s sin
     reconectar. Revisa end_reason "abandono" y el evento en events.
   - Escenario C, reconexion: igual que B, pero reconecta a los 30 s. Revisa que el timer
     se cancelo y que el archivo no se guardo como abandono.
   Si no puedes automatizar un escenario con los clientes que tienes, dilo y describe
   como lo intentaste. No lo des por hecho.

4. Responde esta pregunta leyendo el codigo (no la adivines): cuando el profesor se
   desconecta 90 s sin votar y se guarda como "abandono", ¿la sesion queda en estado
   terminado para el profesor? ¿Puede volver a entrar a esa misma sesion despues?
   Cita archivo y linea.

5. No cambies codigo salvo que encuentres un bug claro. Si lo cambias, dime cual y por que.
   No reconstruyas la imagen, no reinicies nada, no toques system_prompt.txt ni
   config.production.yaml, y no toques el puerto 8085.

Al terminar, entregame un resumen de maximo 20 lineas:
- resultado de cada escenario (A, B, C) con evidencia (fragmento de JSON o log),
- respuesta a la pregunta 4 con archivo y linea,
- cambios que hiciste (si hubo),
- que no pudiste verificar.
