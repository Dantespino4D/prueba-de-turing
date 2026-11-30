Lee experimentos/INSTRUCCIONES_BOB.md (reglas del bloque B). Tarea corta: SOLO el JavaScript
de la pantalla de cierre. Ya existe el HTML (static/index.html, div id="screen-closed").
No hagas nada mas.

Que falta:
- static/professor.js no muestra screen-closed. Si el profesor reconecta a una sesion
  con state "finished" y sin mensaje "result" (caso abandono), hay que mostrar
  screen-closed. Revisa alrededor de la linea 186 (state === "finished").
- El flujo normal (voto, resultado) no debe cambiar.
- El texto de la pantalla no debe revelar si la respuesta fue humana o IA.

Reglas:
- Cambio minimo, solo static/professor.js. No toques app/, config ni system_prompt.txt.
- No reconstruyas la imagen, no reinicies nada, no uses el puerto 8085.

Al terminar, dame en menos de 10 lineas: el cambio (linea y que hace), y como lo verificaste.
Si no puedes probar el navegador, dilo.
