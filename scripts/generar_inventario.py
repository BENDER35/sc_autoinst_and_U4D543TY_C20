#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Genera un inventario de las aplicaciones instaladas en este equipo Linux y
las traduce a equivalentes de Android (Termux / F-Droid / Play Store).

Uso:
    python3 scripts/generar_inventario.py
    python3 scripts/generar_inventario.py --salida inventory/apps.json

El fichero resultante es la entrada de scripts/auto_install_android.sh.
No instala nada: sólo inventaría, mapea y calcula tamaños estimados.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import subprocess
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT / "inventory" / "apps.json"
CATALOG = ROOT / "catalog" / "mapping.tsv"

DESKTOP_DIRS = (
    "/usr/share/applications",
    "/usr/local/share/applications",
    "/var/lib/snapd/desktop/applications",
    os.path.expanduser("~/.local/share/applications"),
    os.path.expanduser("~/.local/share/flatpak/exports/share/applications"),
    "/var/lib/flatpak/exports/share/applications",
)

# Reglas por categoría cuando no hay entrada exacta en el catálogo.
CATEGORY_FALLBACK = {
    "WebBrowser": ("Firefox", "play", "org.mozilla.firefox", 140, 21),
    "Browser": ("Firefox", "play", "org.mozilla.firefox", 140, 21),
    "Email": ("K-9 Mail", "fdroid", "com.fsck.k9", 25, 21),
    "InstantMessaging": ("Cliente de mensajería", "search", "messenger", 60, 21),
    "Chat": ("Cliente de mensajería", "search", "messenger", 60, 21),
    "IRCClient": ("Cliente IRC", "search", "IRC", 15, 21),
    "FileTransfer": ("Cliente de transferencias (alternativa)", "search", "file transfer", 20, 21),
    "P2P": ("Cliente P2P (alternativa)", "search", "P2P client", 30, 21),
    "Video": ("VLC", "play", "org.videolan.vlc", 70, 21),
    "Audio": ("VLC", "play", "org.videolan.vlc", 70, 21),
    "AudioVideo": ("VLC", "play", "org.videolan.vlc", 70, 21),
    "Player": ("VLC", "play", "org.videolan.vlc", 70, 21),
    "Recorder": ("Grabador (alternativa)", "search", "screen recorder", 30, 21),
    "Office": ("WPS Office", "play", "cn.wps.moffice_eng", 150, 21),
    "WordProcessor": ("WPS Office", "play", "cn.wps.moffice_eng", 150, 21),
    "Spreadsheet": ("WPS Office", "play", "cn.wps.moffice_eng", 150, 21),
    "Presentation": ("WPS Office", "play", "cn.wps.moffice_eng", 150, 21),
    "Viewer": ("Visor de documentos", "play", "com.google.android.apps.pdfviewer", 40, 21),
    "Graphics": ("Editor de imágenes (alternativa)", "search", "image editor", 50, 21),
    "RasterGraphics": ("Editor de imágenes (alternativa)", "search", "image editor", 50, 21),
    "Scanning": ("Escáner (alternativa)", "search", "document scanner", 40, 21),
    "TextEditor": ("Markor", "fdroid", "net.gsantner.markor", 12, 21),
    "Utility": ("Utilidad (alternativa)", "search", "utility", 20, 21),
    "TerminalEmulator": ("Termux", "play", "com.termux", 35, 24),
    "ConsoleOnly": ("Termux", "play", "com.termux", 35, 24),
    "Monitor": ("Monitor del sistema (Termux)", "termux", "htop", 10, 24),
    "Archiving": ("7-Zip (Termux)", "termux", "7zip", 12, 24),
    "Compression": ("7-Zip (Termux)", "termux", "7zip", 12, 24),
    "Calculator": ("Calculadora (alternativa)", "search", "calculator", 8, 21),
    "Settings": ("Ajustes de Android (no aplicable)", "none", "", 0, 21),
    "DesktopSettings": ("Ajustes de Android (no aplicable)", "none", "", 0, 21),
    "System": ("Herramienta de sistema (no aplicable)", "none", "", 0, 21),
    "PackageManager": ("Gestión de paquetes (no aplicable)", "none", "", 0, 21),
    "SoftwareManagement": ("Gestión de paquetes (no aplicable)", "none", "", 0, 21),
    "Emulator": ("Emulador (no aplicable)", "none", "", 0, 21),
    "Game": ("Juego (sin equivalente verificado)", "search", "game", 200, 21),
    "ActionGame": ("Juego (sin equivalente verificado)", "search", "game", 200, 21),
    "AdventureGame": ("Juego (sin equivalente verificado)", "search", "game", 200, 21),
    "RolePlaying": ("Juego (sin equivalente verificado)", "search", "game", 200, 21),
    "Development": ("Entorno de desarrollo (Termux)", "termux", "clang", 250, 24),
    "Network": ("Utilidad de red (alternativa)", "search", "network utility", 20, 21),
    "Security": ("Herramienta de seguridad (alternativa)", "search", "security", 25, 21),
    "Dictionary": ("Diccionario (alternativa)", "search", "dictionary", 15, 21),
    "Documentation": ("Documentación (no aplicable)", "none", "", 0, 21),
    "Education": ("App educativa (alternativa)", "search", "education", 40, 21),
}

INST_TYPES = {"play", "fdroid", "termux", "apk", "search", "none"}
AUTO_TYPES = {"play", "fdroid", "termux", "apk"}


def run(cmd: str, timeout: int = 30) -> str:
    try:
        return subprocess.run(
            cmd, shell=True, text=True, capture_output=True, timeout=timeout
        ).stdout
    except (subprocess.SubprocessError, OSError):
        return ""


def norm(text: str) -> str:
    text = unicodedata.normalize("NFKD", str(text))
    text = "".join(c for c in text if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9]+", "", text.lower())


def parse_bool(value: str) -> bool:
    return str(value).strip().lower() in {"1", "true", "si", "yes"}


def load_catalog(path: Path) -> list[dict]:
    patrones: list[dict] = []
    with path.open(encoding="utf-8") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            cols = line.split("\t")
            if len(cols) < 10:
                continue
            (pat, name, typ, ident, cat, mb, api, auto, alts, notes) = cols[:10]
            typ = typ.strip()
            if typ not in INST_TYPES:
                continue
            patrones.append(
                {
                    "pattern": pat.strip(),
                    "exact": pat.strip().startswith("="),
                    "key": norm(pat.strip().lstrip("=")),
                    "name": name.strip(),
                    "type": typ,
                    "id": ident.strip(),
                    "category": cat.strip(),
                    "mb": int(mb.strip() or 0),
                    "api": int(api.strip() or 21),
                    "auto": parse_bool(auto) and typ in AUTO_TYPES,
                    "alternatives": [a.strip() for a in alts.split("|") if a.strip() and a.strip() != "none"],
                    "notes": notes.strip(),
                }
            )
    # Las reglas más específicas se comprueban primero.
    patrones.sort(key=lambda p: (-len(p["key"]), p["exact"] is False))
    return patrones


def match_catalog(name: str, patrones: list[dict]) -> dict | None:
    key = norm(name)
    if not key:
        return None
    for p in patrones:
        if p["exact"]:
            if key == p["key"]:
                return p
        elif len(p["key"]) >= 3:
            patron = r"(?<![a-z0-9])" + re.escape(p["key"])
            # Los patrones cortos exigen palabra completa (evita 'git' en 'digital'
            # o 'vlc' en 'libvlccore9'); los largos admiten prefijo para capturar
            # nombres compuestos como 'Thunderbird Mail' o 'LibreOffice Writer'.
            if len(p["key"]) >= 4:
                patron += r"\w*"
            else:
                patron += r"(?![a-z0-9])"
            if re.search(patron, key):
                return p
    return None


def from_fallback(categories: str) -> dict:
    cats = [c.strip() for c in re.split(r"[;,]", categories or "") if c.strip()]
    for cat in cats:
        if cat in CATEGORY_FALLBACK:
            name, typ, ident, mb, api = CATEGORY_FALLBACK[cat]
            return {
                "pattern": "category:" + cat,
                "name": name,
                "type": typ,
                "id": ident,
                "category": cat,
                "mb": mb,
                "api": api,
                "auto": typ in AUTO_TYPES,
                "alternatives": [],
                "notes": f"Alternativa genérica por categoría '{cat}'; revisar antes de instalar.",
            }
    return {
        "pattern": "category:generic",
        "name": "Sin equivalente verificado",
        "type": "none",
        "id": "",
        "category": cats[0] if cats else "Unknown",
        "mb": 0,
        "api": 21,
        "auto": False,
        "alternatives": [],
        "notes": "No hay equivalente Android verificado; busca una alternativa en F-Droid/Play Store.",
    }


def desktop_entries() -> list[dict]:
    encontrados: list[dict] = []
    vistos: set[tuple[str, str]] = set()
    for carpeta in DESKTOP_DIRS:
        try:
            ficheros = sorted(Path(carpeta).glob("*.desktop"))
        except OSError:
            continue
        for fichero in ficheros:
            try:
                texto = fichero.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            campos: dict[str, str] = {}
            for linea in texto.splitlines():
                if "=" in linea and not linea.startswith(("#", "[")):
                    k, v = linea.split("=", 1)
                    campos.setdefault(k.strip(), v.strip())
            nombre = campos.get("Name", "")
            if not nombre or parse_bool(campos.get("NoDisplay", "false")) or parse_bool(campos.get("Hidden", "false")):
                continue
            ejecutable = campos.get("Exec", "").split()[0] if campos.get("Exec") else ""
            clave = (norm(nombre), ejecutable)
            if clave in vistos:
                continue
            vistos.add(clave)
            if "snapd" in str(fichero):
                origen = "snap"
            elif "flatpak" in str(fichero):
                origen = "flatpak"
            else:
                origen = "desktop"
            encontrados.append(
                {
                    "nombre": nombre,
                    "origen": origen,
                    "identificador": fichero.name,
                    "categoria": campos.get("Categories", ""),
                    "ejecutable": ejecutable,
                }
            )
    return encontrados


def snap_entries() -> list[dict]:
    salida = run("snap list 2>/dev/null")
    resultado = []
    for linea in salida.splitlines()[1:]:
        cols = linea.split()
        if len(cols) >= 2:
            resultado.append(
                {
                    "nombre": cols[0],
                    "origen": "snap",
                    "identificador": f"snap:{cols[0]}",
                    "categoria": "",
                    "version": cols[1] if len(cols) > 1 else "",
                }
            )
    return resultado


def flatpak_entries() -> list[dict]:
    salida = run("flatpak list --app 2>/dev/null")
    resultado = []
    for linea in salida.splitlines():
        cols = linea.split("\t")
        if not cols or not cols[0].strip():
            continue
        nombre = cols[1].strip() if len(cols) > 1 else cols[0].strip()
        resultado.append(
            {
                "nombre": nombre,
                "origen": "flatpak",
                "identificador": f"flatpak:{cols[0].strip()}",
                "categoria": "",
                "version": cols[2].strip() if len(cols) > 2 else "",
            }
        )
    return resultado


def apt_entries() -> list[dict]:
    salida = run("apt-mark showmanual 2>/dev/null")
    return [
        {
            "nombre": linea.strip(),
            "origen": "apt",
            "identificador": f"apt:{linea.strip()}",
            "categoria": "CLI",
            "version": "",
        }
        for linea in salida.splitlines()
        if linea.strip()
    ]


def host_disks() -> list[dict]:
    discos: list[dict] = []
    salida = run("df -PB1 2>/dev/null")
    for linea in salida.splitlines()[1:]:
        cols = linea.split()
        if len(cols) < 6:
            continue
        dispositivo, total, usado, libre, _pct, mount = cols[:6]
        if not total.isdigit() or total == "0":
            continue
        if any(x in dispositivo for x in ("tmpfs", "devtmpfs", "overlay", "squashfs")):
            continue
        if mount.startswith(("/snap/", "/proc", "/sys", "/dev")):
            continue
        total_gb = round(int(total) / 1e9, 2)
        if total_gb < 0.5:
            continue
        discos.append(
            {
                "dispositivo": dispositivo,
                "punto_montaje": mount,
                "tamano_gb": total_gb,
                "usado_gb": round(int(usado) / 1e9, 2),
                "libre_gb": round(int(libre) / 1e9, 2),
            }
        )
    # Particiones físicas vistas por el kernel (para contexto, no para calcular espacio).
    particiones = []
    raw = Path("/proc/partitions")
    if raw.exists():
        try:
            for linea in raw.read_text().splitlines()[2:]:
                cols = linea.split()
                if len(cols) >= 4 and cols[3].isdigit() and int(cols[3]) > 0:
                    particiones.append(
                        {"nombre": cols[3], "tamano_gb": round(int(cols[2]) * 1024 / 1e9, 2)}
                    )
        except OSError:
            pass
    return {"filesystems": discos, "particiones": particiones[:30]}


def prioridad(origen: str) -> int:
    return {"desktop": 0, "flatpak": 1, "snap": 2, "apt": 3}.get(origen, 9)


def construir_inventario(patrones: list[dict]) -> dict:
    crudos = desktop_entries() + flatpak_entries() + snap_entries() + apt_entries()
    agrupados: dict[str, dict] = {}
    for entry in crudos:
        key = norm(entry["nombre"])
        if not key:
            continue
        actual = agrupados.setdefault(
            key,
            {"nombre": entry["nombre"], "origenes": [], "ids": [], "categorias": []},
        )
        if entry["origen"] not in actual["origenes"]:
            actual["origenes"].append(entry["origen"])
        if entry["identificador"] not in actual["ids"]:
            actual["ids"].append(entry["identificador"])
        if entry["categoria"] and entry["categoria"] not in actual["categorias"]:
            actual["categorias"].append(entry["categoria"])
        if prioridad(entry["origen"]) < prioridad(actual.get("_origen_principal", "apt")):
            actual["_origen_principal"] = entry["origen"]
            actual["nombre"] = entry["nombre"]

    apps = []
    for key, item in agrupados.items():
        principal = item.get("_origen_principal", item["origenes"][0])
        cats = ";".join(item["categorias"])
        mapped = match_catalog(item["nombre"], patrones)
        if mapped is None:
            mapped = match_catalog(key, patrones)
        if mapped is None:
            mapped = from_fallback(cats)
        confianza = "catalogo" if mapped["pattern"].startswith(("=",)) or not mapped["pattern"].startswith("category:") else "heuristica"
        # Reglas sin '=' también son del catálogo, pero menos exactas.
        if mapped["pattern"].startswith("category:"):
            confianza = "generica"
        elif not mapped["pattern"].startswith("="):
            confianza = "catalogo-parcial"
        apps.append(
            {
                "clave": key,
                "nombre": item["nombre"],
                "origenes": sorted(set(item["origenes"])),
                "ids": item["ids"][:8],
                "categoria": mapped["category"] or (item["categorias"][0] if item["categorias"] else "Unknown"),
                "destino": {
                    "nombre": mapped["name"],
                    "tipo": mapped["type"],
                    "id": mapped["id"],
                    "mb_estimados": mapped["mb"],
                    "api_minima": mapped["api"],
                    "auto": mapped["auto"],
                    "alternativas": mapped["alternatives"],
                    "notas": mapped["notes"],
                    "confianza": confianza,
                },
            }
        )
    apps.sort(key=lambda a: (not a["destino"]["auto"], norm(a["nombre"])))
    return {
        "esquema": 1,
        "generado": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat(),
        "maquina": {
            "sistema": run(". /etc/os-release && echo $PRETTY_NAME 2>/dev/null").strip(),
            "arquitectura": run("uname -m").strip(),
            "usuario": os.environ.get("USER", ""),
        },
        "discos": host_disks(),
        "totales": {
            "aplicaciones": len(apps),
            "auto_instalables": sum(1 for a in apps if a["destino"]["auto"]),
            "sin_equivalente": sum(1 for a in apps if a["destino"]["tipo"] == "none"),
        },
        "apps": apps,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--salida", type=Path, default=DEFAULT_OUT, help="Fichero JSON de salida")
    parser.add_argument("--catalogo", type=Path, default=CATALOG, help="Fichero TSV de equivalencias")
    args = parser.parse_args()

    if not args.catalogo.exists():
        raise SystemExit(f"No existe el catálogo: {args.catalogo}")
    datos = construir_inventario(load_catalog(args.catalogo))
    args.salida.parent.mkdir(parents=True, exist_ok=True)
    args.salida.write_text(json.dumps(datos, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    resumen = [
        "INVENTARIO DE APLICACIONES -> ANDROID",
        "=" * 40,
        f"Generado: {datos['generado']}",
        f"Sistema: {datos['maquina']['sistema']} ({datos['maquina']['arquitectura']})",
        "",
        f"Aplicaciones detectadas: {datos['totales']['aplicaciones']}",
        f"Auto-instalables:        {datos['totales']['auto_instalables']}",
        f"Sin equivalente directo: {datos['totales']['sin_equivalente']}",
        "",
        "Discos detectados:",
    ]
    for d in datos["discos"]["filesystems"]:
        resumen.append(
            f"  {d['dispositivo']:<18} {d['punto_montaje']:<28} "
            f"{d['tamano_gb']:>8} GB  (libre {d['libre_gb']} GB)"
        )
    (args.salida.parent / "resumen.txt").write_text("\n".join(resumen) + "\n", encoding="utf-8")
    print("\n".join(resumen))


if __name__ == "__main__":
    main()
