"""Mirar la fuente antes de modelar."""
import requests

BASE = "https://statsapi.mlb.com/api/v1"

r = requests.get(f"{BASE}/schedule",
                 params={"sportId": 1, "date": "2025-09-28", "hydrate": "linescore"},
                 timeout=30)
r.raise_for_status()                       # si no fue 200, falla aquí y no más adelante
juegos = r.json()["dates"][0]["games"]
print("Juegos ese dia:", len(juegos))

for g in juegos[:3]:
    casa, visita = g["teams"]["home"], g["teams"]["away"]
    print(g["gamePk"], g["status"]["codedGameState"],
          visita["team"]["name"], visita.get("score"), "@",
          casa["team"]["name"], casa.get("score"))

pk = juegos[0]["gamePk"]
box = requests.get(f"{BASE}/game/{pk}/boxscore", timeout=30).json()
jugadores = box["teams"]["home"]["players"]
print("Tipo de 'players':", type(jugadores).__name__, "| primeras llaves:", list(jugadores)[:3])
print(box["info"])