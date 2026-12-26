-- Bronze: una fila por archivo, payload como texto, con linaje.
CREATE SCHEMA IF NOT EXISTS bronze;

CREATE TABLE IF NOT EXISTS bronze.respuestas (
  endpoint     VARCHAR,
  request_key  VARCHAR,
  extracted_at TIMESTAMP,
  payload      JSON,
  archivo      VARCHAR PRIMARY KEY,          -- un archivo entra una sola vez
  ingerido_en  TIMESTAMP DEFAULT current_timestamp
);

INSERT INTO bronze.respuestas (endpoint, request_key, extracted_at, payload, archivo)
SELECT content->>'$.endpoint',
       content->>'$.request_key',
       CAST(content->>'$.extracted_at' AS TIMESTAMP),
       content->'$.payload',
       filename
FROM read_text('data/raw/*/*.json')
WHERE filename NOT IN (SELECT archivo FROM bronze.respuestas);

-- Vista auxiliar: la respuesta más reciente de cada petición.
CREATE OR REPLACE VIEW bronze.ultima AS
SELECT * FROM bronze.respuestas
QUALIFY ROW_NUMBER() OVER (PARTITION BY endpoint, request_key ORDER BY extracted_at DESC) = 1;
