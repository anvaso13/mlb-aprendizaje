-- Gold: respuestas a preguntas de negocio. Se recalcula completo en cada corrida.
CREATE SCHEMA IF NOT EXISTS gold;

-- ¿Cómo evolucionó cada equipo, juego a juego? (racha con gaps and islands)
CREATE OR REPLACE TABLE gold.team_game_log AS
WITH g AS (
  SELECT *, CASE WHEN runs_scored > runs_allowed THEN 'W' ELSE 'L' END AS result,
         ROW_NUMBER() OVER (PARTITION BY season, team_id ORDER BY official_date, game_pk) AS n
  FROM silver.fact_team_game WHERE game_type = 'R'
),
islas AS (
  SELECT *, n - ROW_NUMBER() OVER (PARTITION BY season, team_id, result ORDER BY n) AS isla
  FROM g
)
SELECT season, team_id, game_pk, official_date, n AS team_game_number, opponent_id, is_home,
       runs_scored, runs_allowed, result,
       SUM(runs_scored - runs_allowed) OVER (PARTITION BY season, team_id ORDER BY n) AS run_diff_to_date,
       result || ROW_NUMBER() OVER (PARTITION BY season, team_id, result, isla ORDER BY n) AS streak
FROM islas;

-- ¿Quién es bueno y quien tuvo suerte?
CREATE OR REPLACE TABLE gold.team_season_summary AS
WITH a AS (
  SELECT season, team_id, COUNT(*) AS games,
         COUNT(*) FILTER (result = 'W') AS wins, COUNT(*) FILTER (result = 'L') AS losses,
         SUM(runs_scored) AS rs, SUM(runs_allowed) AS ra,
         arg_max(streak, team_game_number) AS current_streak
  FROM gold.team_game_log GROUP BY ALL
)
SELECT a.season, a.team_id, t.team_abbreviation, a.games, a.wins, a.losses,
       ROUND(a.wins / a.games, 3) AS win_pct, a.rs, a.ra, a.rs - a.ra AS run_diff,
       ROUND(a.games * a.rs^1.83 / (a.rs^1.83 + a.ra^1.83), 1)          AS expected_wins,
       ROUND(a.wins - a.games * a.rs^1.83 / (a.rs^1.83 + a.ra^1.83), 1) AS luck_wins,
       a.current_streak
FROM a LEFT JOIN silver.dim_team t USING (team_id);

-- ¿Quién batea mejor? Tasas desde sumas, nunca promedios de promedios.
CREATE OR REPLACE TABLE gold.player_batting AS
SELECT g.season, b.player_id, ANY_VALUE(b.player_name) AS player_name,
       COUNT(*) AS games, SUM(b.pa) AS pa, SUM(b.ab) AS ab, SUM(b.h) AS h, SUM(b.hr) AS hr,
       ROUND(SUM(b.h) / NULLIF(SUM(b.ab), 0), 3) AS avg,
       ROUND(SUM(b.h + b.bb + b.hbp) / NULLIF(SUM(b.ab + b.bb + b.hbp + b.sf), 0), 3) AS obp,
       ROUND(SUM(b.tb) / NULLIF(SUM(b.ab), 0), 3) AS slg,
       ROUND(SUM(b.h + b.bb + b.hbp) / NULLIF(SUM(b.ab + b.bb + b.hbp + b.sf), 0)
             + SUM(b.tb) / NULLIF(SUM(b.ab), 0), 3) AS ops
FROM silver.fact_batting_game b JOIN silver.fact_game g USING (game_pk)
WHERE g.game_type = 'R' GROUP BY g.season, b.player_id;

CREATE OR REPLACE TABLE gold.player_pitching AS
SELECT g.season, p.player_id, ANY_VALUE(p.player_name) AS player_name, SUM(p.outs) AS outs,
       SUM(p.outs) // 3 || '.' || SUM(p.outs) % 3 AS ip,
       ROUND(27 * SUM(p.er) / NULLIF(SUM(p.outs), 0), 2)       AS era,
       ROUND(3 * SUM(p.bb + p.h) / NULLIF(SUM(p.outs), 0), 2)  AS whip
FROM silver.fact_pitching_game p JOIN silver.fact_game g USING (game_pk)
WHERE g.game_type = 'R' GROUP BY g.season, p.player_id;
