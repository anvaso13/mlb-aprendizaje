"""Ejecuta una consulta:  python consultar.py "SELECT ..." """
import sys

import duckdb

duckdb.connect("mlb.duckdb", read_only=True).sql(sys.argv[1]).show(max_width=200)