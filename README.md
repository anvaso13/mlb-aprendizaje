# Pipeline de datos MLB

Extrae los juegos de la API pública de la MLB, los organiza en tres capas
con SQL y comprueba los resultados contra la tabla oficial.

![Los White Sox ganaron 11 juegos menos de lo esperado](imagenes/white-sox.png)

## Qué encontré en la temporada 2025
- **White Sox:** ganaron 60 juegos cuando se esperaban unos 71.
  Perdieron 36 de los 51 que se decidieron por una carrera.
- **Cleveland:** ganó 88 juegos con una diferencia de carreras de -6.

## Cómo funciona
| Capa | Qué hace |
|---|---|
| Extracción | Guarda la respuesta original y evita copias repetidas |
| Bronze | Carga los archivos en DuckDB |
| Silver | Convierte el JSON en tablas limpias |
| Gold | Calcula récords, rachas y promedios |

Seis chequeos de calidad revisan cada corrida. El récord calculado
de los 30 equipos coincide con el oficial.

## Cómo ejecutarlo
```powershell
pip install -r requirements.txt
python extraer.py 2025-03-01 2025-11-30
python pipeline.py
```

## Herramientas
Python, SQL, DuckDB, pytest

## Créditos
Aprendí con el proyecto [MLB-Daily-Games-ETL-Pipeline](https://github.com/Stanly06/MLB-Daily-Games-ETL-Pipeline).