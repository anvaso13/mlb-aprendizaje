-- Silver: columnas tipadas, una fila por entidad, reglas de negocio aplicadas.
CREATE SCHEMA IF NOT EXISTS silver;

-- 1. Juegos ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS silver.fact_game (
  game_pk BIGINT PRIMARY KEY, season INT, game_type VARCHAR, official_date DATE,
  is_completed BOOLEAN, home_team_id INT, away_team_id INT, home_score INT, away_score INT
);

CREATE OR REPLACE TEMP VIEW juegos_nuevos AS
WITH g AS (
  SELECT u.extracted_at, unnest(CAST(d->'$.games' AS JSON[])) AS g
  FROM (SELECT extracted_at, unnest(CAST(payload->'$.dates' AS JSON[])) AS d
        FROM bronze.ultima WHERE endpoint = 'schedule') u
)
SELECT CAST(g->>'$.gamePk' AS BIGINT)            AS game_pk,
       CAST(g->>'$.season' AS INT)               AS season,
       g->>'$.gameType'                          AS game_type,
       CAST(g->>'$.officialDate' AS DATE)        AS official_date,
       g->>'$.status.codedGameState' = 'F'       AS is_completed,
       CAST(g->>'$.teams.home.team.id' AS INT)   AS home_team_id,
       CAST(g->>'$.teams.away.team.id' AS INT)   AS away_team_id,
       CAST(g->>'$.teams.home.score' AS INT)     AS home_score,
       CAST(g->>'$.teams.away.score' AS INT)     AS away_score
FROM g
-- Un juego pospuesto aparece dos veces con el mismo gamePk: gana el terminado.
QUALIFY ROW_NUMBER() OVER (PARTITION BY game_pk ORDER BY is_completed DESC, extracted_at DESC) = 1;

MERGE INTO silver.fact_game t USING juegos_nuevos s ON t.game_pk = s.game_pk
WHEN MATCHED AND NOT (t.is_completed AND NOT s.is_completed) THEN UPDATE SET
  season = s.season, game_type = s.game_type, official_date = s.official_date,
  is_completed = s.is_completed, home_team_id = s.home_team_id, away_team_id = s.away_team_id,
  home_score = s.home_score, away_score = s.away_score
WHEN NOT MATCHED THEN INSERT VALUES (s.game_pk, s.season, s.game_type, s.official_date,
  s.is_completed, s.home_team_id, s.away_team_id, s.home_score, s.away_score);

-- 2. La perspectiva del equipo: dos filas por juego --------------------------
CREATE OR REPLACE TABLE silver.fact_team_game AS
SELECT game_pk, season, game_type, official_date, home_team_id AS team_id, away_team_id AS opponent_id,
       TRUE AS is_home, home_score AS runs_scored, away_score AS runs_allowed
FROM silver.fact_game WHERE is_completed
UNION ALL
SELECT game_pk, season, game_type, official_date, away_team_id, home_team_id,
       FALSE, away_score, home_score
FROM silver.fact_game WHERE is_completed;

-- 3. Jugadores: del mapa "ID<playerId>" a filas -------------------------------
CREATE OR REPLACE TEMP VIEW jugadores AS
WITH lados AS (
  SELECT CAST(request_key AS BIGINT) AS game_pk, unnest(['home', 'away']) AS lado, payload
  FROM bronze.ultima WHERE endpoint = 'boxscore'
),
equipo AS (
  SELECT game_pk, payload->('$.teams.' || lado) AS e FROM lados
)
SELECT game_pk, CAST(e->>'$.team.id' AS INT) AS team_id,
       unnest(CAST(e->'$.players.*' AS JSON[])) AS p
FROM equipo;

CREATE OR REPLACE TABLE silver.fact_batting_game AS
SELECT game_pk, team_id,
       CAST(p->>'$.person.id' AS INT) AS player_id,
       p->>'$.person.fullName'        AS player_name,
       COALESCE(CAST(p->>'$.stats.batting.plateAppearances' AS INT), 0) AS pa,
       COALESCE(CAST(p->>'$.stats.batting.atBats' AS INT), 0)      AS ab,
       COALESCE(CAST(p->>'$.stats.batting.runs' AS INT), 0)        AS r,
       COALESCE(CAST(p->>'$.stats.batting.hits' AS INT), 0)        AS h,
       COALESCE(CAST(p->>'$.stats.batting.homeRuns' AS INT), 0)    AS hr,
       COALESCE(CAST(p->>'$.stats.batting.baseOnBalls' AS INT), 0) AS bb,
       COALESCE(CAST(p->>'$.stats.batting.hitByPitch' AS INT), 0)  AS hbp,
       COALESCE(CAST(p->>'$.stats.batting.sacFlies' AS INT), 0)    AS sf,
       COALESCE(CAST(p->>'$.stats.batting.totalBases' AS INT), 0)  AS tb
FROM jugadores
WHERE p->>'$.battingOrder' IS NOT NULL;

CREATE OR REPLACE TABLE silver.fact_pitching_game AS
SELECT game_pk, team_id,
       CAST(p->>'$.person.id' AS INT) AS player_id,
       p->>'$.person.fullName'        AS player_name,
       CAST(p->>'$.stats.pitching.outs' AS INT)                      AS outs,
       COALESCE(CAST(p->>'$.stats.pitching.hits' AS INT), 0)         AS h,
       COALESCE(CAST(p->>'$.stats.pitching.runs' AS INT), 0)         AS r,
       COALESCE(CAST(p->>'$.stats.pitching.earnedRuns' AS INT), 0)   AS er,
       COALESCE(CAST(p->>'$.stats.pitching.baseOnBalls' AS INT), 0)  AS bb,
       COALESCE(CAST(p->>'$.stats.pitching.strikeOuts' AS INT), 0)   AS so
FROM jugadores
WHERE p->>'$.stats.pitching.outs' IS NOT NULL;

-- 4. Referencias ----------------------------------------------------------
CREATE OR REPLACE TABLE silver.dim_team AS
SELECT CAST(t->>'$.id' AS INT) AS team_id, t->>'$.name' AS team_name,
       t->>'$.abbreviation' AS team_abbreviation, t->>'$.division.name' AS division_name
FROM (SELECT request_key, unnest(CAST(payload->'$.teams' AS JSON[])) AS t
      FROM bronze.ultima WHERE endpoint = 'teams')
QUALIFY ROW_NUMBER() OVER (PARTITION BY team_id ORDER BY request_key DESC) = 1;

CREATE OR REPLACE TABLE silver.official_standings AS
SELECT CAST(t->>'$.season' AS INT) AS season, CAST(t->>'$.team.id' AS INT) AS team_id,
       CAST(t->>'$.gamesPlayed' AS INT) AS games, CAST(t->>'$.wins' AS INT) AS wins,
       CAST(t->>'$.losses' AS INT) AS losses, CAST(t->>'$.runsScored' AS INT) AS runs_scored,
       CAST(t->>'$.runsAllowed' AS INT) AS runs_allowed
FROM (SELECT unnest(CAST(rec->'$.teamRecords' AS JSON[])) AS t
      FROM (SELECT unnest(CAST(payload->'$.records' AS JSON[])) AS rec
            FROM bronze.ultima WHERE endpoint = 'standings'));
