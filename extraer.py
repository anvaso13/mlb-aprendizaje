"""Landing: descarga la API y guarda cada respuesta tal como llegó.

    python extraer.py 2025-09-26 2025-09-28
"""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import requests

BASE = "https://statsapi.mlb.com/api/v1"
RAW = Path("data/raw")
REINTENTAR = {429, 500, 502, 503, 504}


def pedir(ruta, params=None, intentos=4):
    """GET con reintentos y espera exponencial: 2, 4, 8 segundos."""
    for i in range(intentos):
        try:
            r = requests.get(f"{BASE}/{ruta}", params=params, timeout=30)
            if r.status_code == 200:
                return r.json()
            if r.status_code not in REINTENTAR:
                r.raise_for_status()           # un 404 no se arregla insistiendo
        except (requests.ConnectionError, requests.Timeout):
            pass
        if i < intentos - 1:
            time.sleep(2 ** (i + 1))
    raise RuntimeError(f"No pude descargar {ruta} después de {intentos} intentos")


def texto_canonico(payload):
    """Mismo contenido -> mismo texto, aunque la API cambie el orden de las llaves."""
    return json.dumps(payload, sort_keys=True, ensure_ascii=False, separators=(",", ":"))


def huella(texto):
    return hashlib.sha256(texto.encode("utf-8")).hexdigest()


def ultima_huella(carpeta, clave):
    archivos = sorted(carpeta.glob(f"{clave}__*.json"))
    return json.loads(archivos[-1].read_text(encoding="utf-8"))["sha256"] if archivos else None


def guardar(endpoint, clave, payload):
    """Escribe un sobre JSON nuevo. Si nada cambió desde la última vez, no escribe."""
    carpeta = RAW / endpoint
    carpeta.mkdir(parents=True, exist_ok=True)
    sha = huella(texto_canonico(payload))
    if ultima_huella(carpeta, clave) == sha:
        return "sin cambios"
    ahora = datetime.now(timezone.utc)
    sobre = {"endpoint": endpoint, "request_key": clave, "extracted_at": ahora.isoformat(),
             "sha256": sha, "payload": payload}
    archivo = carpeta / f"{clave}__{ahora:%Y%m%dT%H%M%S%f}.json"
    archivo.write_text(json.dumps(sobre, ensure_ascii=False), encoding="utf-8")
    return "nuevo"


def main(inicio, fin):
    cuenta = {"nuevo": 0, "sin cambios": 0}
    cal = pedir("schedule", {"sportId": 1, "startDate": inicio, "endDate": fin,
                             "gameType": "R,F,D,L,W", "hydrate": "linescore"})
    cuenta[guardar("schedule", f"{inicio}_{fin}", cal)] += 1

    juegos = [g for d in cal["dates"] for g in d["games"]]
    terminados = sorted({g["gamePk"] for g in juegos if g["status"]["codedGameState"] == "F"})
    
    ##for pk in terminados:
        ##cuenta[guardar("boxscore", str(pk), pedir(f"game/{pk}/boxscore"))] += 1

    with ThreadPoolExecutor(max_workers=8) as pool:
        descargas = pool.map(lambda pk: pedir(f"game/{pk}/boxscore"), terminados)
        for pk, box in zip(terminados, descargas):
            cuenta[guardar("boxscore", str(pk), box)] += 1

    for temporada in sorted({g["season"] for g in juegos}):
        cuenta[guardar("teams", temporada, pedir("teams", {"sportId": 1, "season": temporada}))] += 1
        cuenta[guardar("standings", temporada, pedir("standings", {
            "leagueId": "103,104", "season": temporada, "standingsTypes": "regularSeason"}))] += 1
    print(f"{len(terminados)} juegos terminados | archivos nuevos: {cuenta['nuevo']}"
          f" | sin cambios: {cuenta['sin cambios']}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
