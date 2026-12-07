# Guía didáctica — Autoinstalador Android de Android_U4D543TY

Proyeutu `sc_autoinst_and_U4D543TY_C20` pal dispositivu **Android_U4D543TY** (192.168.1.25, móvil Android).

## 1. Objetivu

Aprender a treslladar software d'un PC Linux a un dispositivu Android de forma
segura, comprobando espaciu, API, arquiteutura y tiendes primero.

## 2. Les pieces

| Ficheru | Función |
|---|---|
| `scripts/generar_inventario.py` | Inventaria'l PC y traduz a Android. |
| `catalog/mapping.tsv` | 138 regles d'equivalencia. |
| `inventory/apps.json` | 897 aplicaciones mapeades. |
| `inventory/dispositivo.json` | Datos de rede (62:e6:95:2f:b6:40). |
| `scripts/auto_install_android.sh` | Plan, aplicación y verificación. |
| `tools/verify_catalog.py` | Valida'l catálogu ensin instalar. |

## 3. Primer contautu

```bash
python3 tools/verify_catalog.py catalog/mapping.tsv
bash scripts/auto_install_android.sh --plan --report /tmp/plan.txt
```

`--plan` nun instala nada.

## 4. Nel dispositivu

```bash
pkg install python git
git clone https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git
cd sc_autoinst_and_U4D543TY_C20
bash scripts/auto_install_android.sh --plan
```

`--apply` instala paquetes Termux y abre les páxines de tienda. Les apps
requieren confirmación manual.

## 5. Perfil

Perfil de móvil: prioriza apps d'usuariu y paquetes Termux; caltién 512 MB de marxe. Evidencia: mDNS Android_U4D543TY.local + servicio _nearbypresence._tcp en el puerto 33051.


## Apéndiz: versión de Windows (.NET)

1. Instala’l SDK de .NET 10 y abre PowerShell en `dotnet/MirrorNet`.
2. Compila con `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Define `GITLAB_TOKEN` o `GH_TOKEN` y executa `MirrorNet.exe --to=gitlab` o `--to=github`.
4. El programa comprueba cada códigu de salida de `git` y avisa si da fallu daqué.


## Apéndiz: Windows

1. Instala WSL2 con `wsl --install` y trabaya dende la distro Ubuntu.
2. Pa sincronizar espeyos dende PowerShell, define `GITLAB_TOKEN` o `GH_TOKEN` y executa’l `.ps1` correspondiente en `scripts/`.
3. Comprueba’l resultáu con `git status` y `git ls-remote` en dambes plataformes.


## Apéndiz: Android

1. Instala Termux dende F-Droid (non de Google Play) y executa `pkg update && pkg install git openssh`.
2. Clona’l repositoriu: `git clone <url> && cd <repo>`.
3. Pa sincronizar espeyos dende’l móvil, define `GITLAB_TOKEN` o `GH_TOKEN` y executa `scripts/mirror-to-gitlab.termux.sh` o `scripts/mirror-to-github.termux.sh`.
4. Comprueba con `git status`, `git ls-remote` y viendo los cambios na otra plataforma.
