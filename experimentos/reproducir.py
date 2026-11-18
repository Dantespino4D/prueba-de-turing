#!/usr/bin/env python3
"""Repite mensajes de profesores REALES (de sesiones guardadas) contra el modelo,
con una o varias configuraciones, y los compara lado a lado. No usa testers.

Ejemplo (una variable distinta por configuracion):
  python reproducir.py /mnt/disco_8TB/historial-turing/version-2 /mnt/disco_8TB/historial-turing/version-5 \\
     --config "p3:prompt=~/prompts/system_prompt_v3.txt,temperature=0.6" \\
     --config "p4:prompt=~/prompts/system_prompt_v4.txt,temperature=0.6" \\
     --max-sesiones 6 -o comparacion.txt

Otro modelo: cargalo en el servidor, corre de nuevo con -j resultados_modelo2.json y compara con:
  python reproducir.py --comparar resultados_a.json resultados_b.json -o comparacion.txt

IMPORTANTE: no lo uses mientras haya una sesion en curso en la app (el servidor RKLLM atiende una peticion a la vez).
"""
import argparse
import glob
import importlib.util
import json
import os
import re
import statistics as st
import sys
import time
import urllib.error
import urllib.request

THINK_RE = re.compile(r"<think>.*?</think>", re.DOTALL | re.IGNORECASE)
EVASIVA = re.compile(r"^(no se|no sé|no tengo|no entiendo|no sabria|no sabría|ni idea|no lo se|no conozco)|a que te refieres|no entend", re.I)
TIC_DINO = re.compile(r"dinosaur|spinosaur|saurio", re.I)
FICHA = re.compile(r"stm32|esp32|cucei|zapopan|robotica|robótica|robots|firmware|microcontrol|pcb", re.I)
RISA = re.compile(r"\bj[as]{3,}j?\b", re.I)


def exp(p):
    return os.path.expanduser(p)


def cargar_prompt(path):
    raw = open(exp(path), encoding="utf-8").read()
    return "\n".join(l for l in raw.splitlines() if not l.startswith("#")).strip()  # igual que la app


def cargar_filtro(path):
    path = exp(path)
    if not os.path.exists(path):
        print(f"AVISO: no encontre el filtro en {path}; se muestran las respuestas sin filtrar.")
        return None
    spec = importlib.util.spec_from_file_location("filtro", path)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    def aplicar(t, mw):
        try:
            return m.limpiar_respuesta(t, max_words=mw, prob_risas=None)   # sin azar en las risas, para comparar
        except TypeError:                                                  # filtro viejo sin prob_risas
            return m.limpiar_respuesta(t, max_words=mw)
    return aplicar


def turnos_de(d):
    """Agrupa mensajes consecutivos del profesor en un turno; guarda las respuestas originales."""
    turnos, prof, orig = [], [], []
    for m in d.get("history", []):
        if m.get("role") == "profesor":
            if orig:
                turnos.append({"prof": prof, "orig": orig})
                prof, orig = [], []
            prof.append((m.get("content") or "")[:1500])
        else:
            orig.append((m.get("source", "?"), m.get("content", "")))
    if prof:
        turnos.append({"prof": prof, "orig": orig})
    return turnos


def historial(turnos, i, modo, propias):
    msgs = []
    for j in range(i):
        msgs.append({"role": "user", "content": "\n".join(turnos[j]["prof"])})
        resp = [c for _, c in turnos[j]["orig"]] if modo == "original" else ([propias[j]] if propias.get(j) else [])
        if resp:
            msgs.append({"role": "assistant", "content": "\n".join(resp)})
    msgs.append({"role": "user", "content": "\n".join(turnos[i]["prof"])})
    return msgs


def extraer(body):
    try:
        return body["choices"][0]["message"]["content"]
    except (KeyError, IndexError, TypeError):
        try:
            return body["choices"][0]["text"]
        except (KeyError, IndexError, TypeError):
            return None


def llamar(url, msgs, sistema, p):
    payload = {"model": "rkllm", "messages": ([{"role": "system", "content": sistema}] if sistema else []) + msgs,
               "stream": False, "temperature": p["temperature"], "top_p": p["top_p"], "top_k": p["top_k"],
               "max_tokens": p["max_tokens"], "repeat_penalty": p["repeat_penalty"],
               "frequency_penalty": 0.0, "presence_penalty": 0.0, "enable_thinking": False}
    req = urllib.request.Request(url.rstrip("/") + "/v1/chat/completions", data=json.dumps(payload).encode(),
                                 headers={"Content-Type": "application/json", "Authorization": "not_required"})
    for _ in range(8):
        try:
            t0 = time.time()
            with urllib.request.urlopen(req, timeout=240) as r:
                body = json.loads(r.read().decode("utf-8"))
            texto = extraer(body)
            if texto is None:
                print("AVISO: formato de respuesta inesperado:", str(body)[:200])
                return "", time.time() - t0
            return THINK_RE.sub("", texto).strip(), time.time() - t0
        except urllib.error.HTTPError as e:
            if e.code == 503:       # servidor ocupado
                time.sleep(3)
                continue
            raise
    return "", 0.0


def metricas(items):
    fil = [i["filtrada"] for i in items if i["filtrada"] is not None]
    if not fil:
        return {}
    n = len(fil)
    norm = [re.sub(r"\W+", " ", f.lower()).strip() for f in fil]
    dup = sum(1 for k, v in __import__("collections").Counter(norm).items() if v > 1 for _ in range(v))
    pct = lambda c: f"{100 * c / n:.0f}%"
    return {"respuestas": n, "palabras (prom.)": f"{st.mean(len(f.split()) for f in fil):.1f}",
            "evasivas ('no se', 'no entiendo'...)": pct(sum(bool(EVASIVA.search(f)) for f in fil)),
            "mencionan dinosaurios": pct(sum(bool(TIC_DINO.search(f)) for f in fil)),
            "recitan la ficha (stm32, cucei...)": pct(sum(bool(FICHA.search(f)) for f in fil)),
            "con risa": pct(sum(bool(RISA.search(f) or "jaja" in f) for f in fil)),
            "respuestas repetidas entre turnos": pct(dup),
            "latencia (s, prom.)": f"{st.mean(i['seg'] for i in items):.1f}"}


def escribir(res, salida):
    nombres = list(res["configs"].keys())
    L = ["CONFIGURACIONES:"]
    for n, p in res["configs"].items():
        L.append(f"  {n}: " + ", ".join(f"{k}={v}" for k, v in p.items()))
    L += ["", "METRICAS (menos es mejor en evasivas, dinosaurios, ficha y repetidas):"]
    ms = {n: metricas([t["resp"][n] for t in res["turnos"] if n in t["resp"]]) for n in nombres}
    claves = list(next(iter(ms.values())).keys()) if ms and next(iter(ms.values())) else []
    w = max(12, max(len(n) for n in nombres) + 2)          # ancho de columna segun el nombre mas largo
    L.append(f"  {'':42}" + "".join(f"{n:>{w}}" for n in nombres))
    for k in claves:
        L.append(f"  {k:42}" + "".join(f"{ms[n].get(k, '-'):>{w}}" for n in nombres))
    L += ["", "=" * 70]
    ultima = None
    for t in res["turnos"]:
        if t["sesion"] != ultima:
            L += ["", f"##### sesion {t['sesion']} #####"]
            ultima = t["sesion"]
        L.append(f"\n[turno {t['turno']}] PROFESOR: " + " / ".join(t["prof"])[:300])
        for src, c in t["orig"][:2]:
            L.append(f"   original ({src}): {c[:160]}")
        for n in nombres:
            r = t["resp"].get(n)
            if r:
                L.append(f"   {n:>10}: {r['filtrada']}   [{r['seg']:.1f}s]")
    open(exp(salida), "w", encoding="utf-8").write("\n".join(L) + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("carpetas", nargs="*")
    ap.add_argument("--url", default="http://127.0.0.1:8085")
    ap.add_argument("--config", action="append", default=[], help='"nombre:prompt=ruta,temperature=0.6,top_k=20,..."')
    ap.add_argument("--prompt", default="~/prueba-turing/system_prompt.txt")
    ap.add_argument("--temperature", type=float, default=0.6)
    ap.add_argument("--top-p", type=float, default=0.9)
    ap.add_argument("--top-k", type=int, default=40)
    ap.add_argument("--repeat-penalty", type=float, default=1.1)
    ap.add_argument("--max-tokens", type=int, default=40)
    ap.add_argument("--max-palabras", type=int, default=18)
    ap.add_argument("--filtro", default="~/prueba-turing/app/filtro_respuesta.py")
    ap.add_argument("--historial", choices=["original", "propio"], default="original",
                    help="original: el contexto es la conversacion real; propio: usa las respuestas nuevas del modelo")
    ap.add_argument("--max-sesiones", type=int, default=6)
    ap.add_argument("--max-turnos", type=int, default=0, help="limite total de turnos (0 = sin limite)")
    ap.add_argument("--solo-ia", action="store_true", help="solo sesiones donde respondio la IA")
    ap.add_argument("-o", default="~/comparacion.txt")
    ap.add_argument("-j", default=None, help="guarda tambien los resultados en JSON")
    ap.add_argument("--comparar", nargs="+", help="unir resultados JSON de corridas anteriores")
    a = ap.parse_args()

    if a.comparar:
        res = {"configs": {}, "turnos": []}
        por_clave = {}
        for f in a.comparar:
            tag = os.path.splitext(os.path.basename(f))[0]
            d = json.load(open(exp(f), encoding="utf-8"))
            for n, p in d["configs"].items():
                res["configs"][f"{tag}:{n}"] = p
            for t in d["turnos"]:
                k = (t["sesion"], t["turno"])
                base = por_clave.setdefault(k, {**{x: t[x] for x in ("sesion", "turno", "prof", "orig")}, "resp": {}})
                for n, r in t["resp"].items():
                    base["resp"][f"{tag}:{n}"] = r
        res["turnos"] = list(por_clave.values())
        escribir(res, a.o)
        print("Comparacion escrita en", exp(a.o))
        return

    if not a.carpetas:
        ap.error("indica al menos una carpeta con sesiones .json (o usa --comparar)")
    filtro = cargar_filtro(a.filtro)

    base = {"prompt": a.prompt, "temperature": a.temperature, "top_p": a.top_p, "top_k": a.top_k,
            "repeat_penalty": a.repeat_penalty, "max_tokens": a.max_tokens}
    configs = {}
    for c in (a.config or ["actual:"]):
        nombre, _, resto = c.partition(":")
        p = dict(base)
        for par in filter(None, resto.split(",")):
            k, _, v = par.partition("=")
            k = k.strip()
            if k not in p:
                sys.exit(f"parametro desconocido en --config: {k}")
            p[k] = type(base[k])(v) if k != "prompt" else v
        configs[nombre] = p

    archivos = []
    for c in a.carpetas:
        archivos += sorted(glob.glob(os.path.join(exp(c), "*.json")))
    sesiones = []
    for f in archivos:
        d = json.load(open(f, encoding="utf-8"))
        if a.solo_ia and d.get("responder") not in ("ia", "ia_fallback"):
            continue
        t = turnos_de(d)
        if t:
            sesiones.append((os.path.basename(f)[7:22] + "_" + d.get("session_id", "")[:4], t))
    sesiones = sesiones[:a.max_sesiones]
    if not sesiones:
        sys.exit("No encontre sesiones con mensajes.")

    res = {"configs": configs, "turnos": []}
    total = 0
    for sid, turnos in sesiones:
        for i, t in enumerate(turnos):
            if a.max_turnos and total >= a.max_turnos:
                break
            res["turnos"].append({"sesion": sid, "turno": i + 1, "prof": t["prof"], "orig": t["orig"], "resp": {}})
            total += 1
    print(f"{len(sesiones)} sesiones, {len(res['turnos'])} turnos, {len(configs)} configuraciones "
          f"(~{len(res['turnos']) * len(configs) * 6 // 60} min aprox.)")

    # calentamiento
    llamar(a.url, [{"role": "user", "content": "hola"}], "", {**base, "max_tokens": 5})

    for nombre, p in configs.items():
        sistema = cargar_prompt(p["prompt"])
        propias, cont = {}, 0
        for sid, turnos in sesiones:
            propias[sid] = {}
            for i, t in enumerate(turnos):
                reg = next((x for x in res["turnos"] if x["sesion"] == sid and x["turno"] == i + 1), None)
                if reg is None:
                    continue
                msgs = historial(turnos, i, a.historial, propias[sid])
                texto, seg = llamar(a.url, msgs, sistema, p)
                fin = filtro(texto, a.max_palabras) if filtro and texto else texto
                propias[sid][i] = fin
                reg["resp"][nombre] = {"raw": texto, "filtrada": fin, "seg": seg}
                cont += 1
                print(f"  [{nombre}] {cont}/{len(res['turnos'])} {seg:.1f}s  {fin[:60]}", flush=True)

    escribir(res, a.o)
    if a.j:
        json.dump(res, open(exp(a.j), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("\nComparacion escrita en", exp(a.o))


if __name__ == "__main__":
    main()
