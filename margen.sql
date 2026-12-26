SELECT t.team_abbreviation AS equipo,
       CASE WHEN ABS(l.runs_scored - l.runs_allowed) <= 4 THEN 'cerrado' ELSE 'paliza' END AS tipo,
       COUNT(*) AS juegos,
       SUM(CASE WHEN l.result = 'W' THEN 1 ELSE 0 END) AS victorias,
       SUM(CASE WHEN l.result = 'L' THEN 1 ELSE 0 END) AS derrotas,
       SUM(l.runs_scored - l.runs_allowed) AS diferencia
FROM gold.team_game_log l
JOIN silver.dim_team t ON t.team_id = l.team_id
WHERE t.team_abbreviation IN ('CLE', 'TEX', 'CWS')
GROUP BY ALL
ORDER BY equipo, tipo