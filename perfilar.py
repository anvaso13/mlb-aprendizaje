"""Perfilar la fuente: preguntas que hago a los datos antes de modelar."""
import json
from collections import Counter

import requests

r = requests.get("https://statsapi.mlb.com/api/v1/schedule",
                 params={"sportId": 1, "startDate": "2025-03-01", "endDate": "2025-11-30",
                         "gameType": "R,F,D,L,W"}, timeout=60)
r.raise_for_status()
juegos = [g for d in r.json()["dates"] for g in d["games"]]

# 1. ¿Cuántas filas hay y es única la clave?
veces = Counter(g["gamePk"] for g in juegos)
repetidos = [pk for pk, n in veces.items() if n > 1]
print("Entradas:", len(juegos), "| juegos distintos:", len(veces), "| repetidos:", len(repetidos))

# 2. ¿Qué valores toma cada estado?
print("\nEstados:")
for estado, n in Counter((g["status"]["abstractGameState"], g["status"]["codedGameState"],
                          g["status"]["detailedState"]) for g in juegos).most_common():
    print(f"  {n:>5}  {estado}")

# 3. ¿Qué campos faltan a veces?
print("\nCampos que no siempre vienen:")
for campo, n in Counter(c for g in juegos for c in g).items():
    if n < len(juegos):
        print(f"  {campo}: falta en {len(juegos) - n}")

# 4. Miro de cerca un caso raro
print("\nUn juego repetido:")
for g in juegos:
    if repetidos and g["gamePk"] == repetidos[0]:
        print(" ", g["gamePk"], g["gameDate"], g["officialDate"], g["status"]["detailedState"])

# 5. ¿Qué combinación de estados tiene cada juego repetido?
grupos = {}
for g in juegos:
    if veces[g["gamePk"]] > 1:
        grupos.setdefault(g["gamePk"], []).append(g)

print("\nCombinaciones de estados:")
for combo, n in Counter(tuple(g["status"]["detailedState"] for g in gs) for gs in grupos.values()).items():
    print(f"  {n:>3}  {combo}")

# 6. Los que no tienen ninguna entrada pospuesta
raros = [gs for gs in grupos.values()
         if all(g["status"]["detailedState"] != "Postponed" for g in gs)]
print("\nRepetidos sin pospuesto:", len(raros))

# 7. Comparo las dos entradas de uno, campo por campo
a, b = raros[0]
print("\nDiferencias del juego", a["gamePk"])
for campo in sorted(set(a) | set(b)):
    if a.get(campo) != b.get(campo):
        print(f"  {campo}: {a.get(campo)}  ->  {b.get(campo)}")