import extraer


def test_la_huella_ignora_el_orden_de_las_llaves():
    a = extraer.texto_canonico({"a": 1, "b": 2})
    b = extraer.texto_canonico({"b": 2, "a": 1})
    assert extraer.huella(a) == extraer.huella(b)


def test_no_guarda_dos_veces_lo_mismo(tmp_path, monkeypatch):
    monkeypatch.setattr(extraer, "RAW", tmp_path)
    assert extraer.guardar("teams", "2025", {"x": 1}) == "nuevo"
    assert extraer.guardar("teams", "2025", {"x": 1}) == "sin cambios"
    assert extraer.guardar("teams", "2025", {"x": 2}) == "nuevo"
