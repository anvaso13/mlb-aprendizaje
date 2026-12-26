"""Bronze -> Silver -> Gold -> calidad. Se puede correr las veces que quieras."""
from pathlib import Path

import duckdb

from calidad import revisar

con = duckdb.connect("mlb.duckdb")
for archivo in sorted(Path("sql").glob("*.sql")):
    con.execute(archivo.read_text(encoding="utf-8"))
    print("listo:", archivo.name)

for tabla in ("bronze.respuestas", "silver.fact_game", "silver.fact_batting_game", "gold.team_season_summary"):
    print(f"{tabla:<28}", con.execute(f"SELECT COUNT(*) FROM {tabla}").fetchone()[0], "filas")

revisar(con)
con.close()
