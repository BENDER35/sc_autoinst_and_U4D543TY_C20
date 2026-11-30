#!/usr/bin/env python3
"""Valida catalog/mapping.tsv sin instalar nada."""
from __future__ import annotations

import sys
from pathlib import Path

VALID_TIPOS = {"play", "fdroid", "termux", "apk", "search", "none"}


def main() -> int:
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("catalog/mapping.tsv")
    lines = path.read_text(encoding="utf-8").splitlines()
    rows = [line for line in lines if line.strip() and not line.startswith("#")]
    errors: list[str] = []
    for n, row in enumerate(rows, 1):
        cols = row.split("\t")
        if len(cols) != 10:
            errors.append(f"fila {n}: {len(cols)} columnas, se esperaban 10")
            continue
        pattern, name, tipo, ident, category, mb, api, auto, alt, notes = cols
        if not pattern:
            errors.append(f"fila {n}: pattern vacío")
        if tipo not in VALID_TIPOS:
            errors.append(f"fila {n}: tipo '{tipo}' no válido")
        if auto not in {"0", "1"}:
            errors.append(f"fila {n}: auto debe ser 0 o 1")
        if not mb.isdigit() or not api.isdigit():
            errors.append(f"fila {n}: MB_estimados y api_min deben ser numéricos")
    if errors:
        print("Catálogo NO válido:")
        for e in errors[:20]:
            print(" -", e)
        return 1
    auto_count = sum(1 for r in rows if r.split("\t")[7] == "1")
    print(f"Catálogo OK: {len(rows)} reglas ({auto_count} automáticas, {len(rows) - auto_count} informativas)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
