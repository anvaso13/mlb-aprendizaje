"""Compuerta de calidad: cada chequeo es una consulta que devuelve las filas malas."""

CHEQUEOS = [
    ("DQ-1", "CRITICO", "Juego terminado sin boxscore", """
        SELECT game_pk FROM silver.fact_game WHERE is_completed
        AND game_pk NOT IN (SELECT game_pk FROM silver.fact_batting_game)"""),
    ("DQ-2", "CRITICO", "Jugador repetido en un juego y equipo", """
        SELECT game_pk, player_id, team_id FROM silver.fact_batting_game
        GROUP BY ALL HAVING COUNT(*) > 1"""),
    ("DQ-3", "CRITICO", "Carreras del equipo distintas a la suma de sus jugadores", """
        SELECT t.game_pk, t.team_id FROM silver.fact_team_game t
        JOIN (SELECT game_pk, team_id, SUM(r) AS r FROM silver.fact_batting_game GROUP BY ALL) b
        USING (game_pk, team_id) WHERE t.runs_scored <> b.r"""),
    ("DQ-4", "CRITICO", "Record distinto a la tabla oficial (temporadas completas)", """
        SELECT * FROM silver.official_standings o JOIN gold.team_season_summary s USING (season, team_id)
        WHERE o.games = s.games AND (o.wins <> s.wins OR o.runs_scored <> s.rs OR o.runs_allowed <> s.ra)"""),
    ("DQ-5", "AVISO", "Equipo con la temporada cargada a medias", """
        SELECT * FROM silver.official_standings o JOIN gold.team_season_summary s USING (season, team_id)
        WHERE s.games < o.games"""),
    ("DQ-6", "CRITICO", "Linea de bateo imposible", """
        SELECT * FROM silver.fact_batting_game WHERE h > ab OR hr > h OR ab > pa"""),

]


def revisar(con):
    criticos = []
    for id_, severidad, nombre, sql in CHEQUEOS:
        malas = con.execute(f"SELECT COUNT(*) FROM ({sql})").fetchone()[0]
        print(f"{'OK   ' if malas == 0 else 'FALLA'} {id_} {severidad:<8} {nombre}: {malas}")
        if malas and severidad == "CRITICO":
            criticos.append(id_)
    if criticos:
        raise SystemExit(f"Compuerta cerrada, no se publica nada: {criticos}")
