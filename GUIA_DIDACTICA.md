# Guía didáctica — Autoinstalador Android de Android_U4D543TY

Proyecto `sc_autoinst_and_U4D543TY_C20` para el dispositivo **Android_U4D543TY** (192.168.1.25, móvil Android).

## 1. Objetivo

Aprender a trasladar de forma segura el software de un PC Linux a un dispositivo
Android, comprobando antes espacio, versión de Android, arquitectura y tiendas.

## 2. Piezas

| Archivo | Función |
|---|---|
| `scripts/generar_inventario.py` | Inventaría el PC y traduce a Android. |
| `catalog/mapping.tsv` | 138 reglas de equivalencia. |
| `inventory/apps.json` | 897 aplicaciones mapeadas. |
| `inventory/dispositivo.json` | Datos de red del dispositivo (62:e6:95:2f:b6:40). |
| `scripts/auto_install_android.sh` | Planificación, aplicación y verificación. |
| `tools/verify_catalog.py` | Valida el catálogo sin instalar. |
| `scripts/mirror-to-*` y `.github/workflows/` | Espejo GitHub ⇄ GitLab. |

## 3. Primer contacto (sin riesgo)

```bash
python3 tools/verify_catalog.py catalog/mapping.tsv
python3 scripts/generar_inventario.py --salida /tmp/apps.json
bash scripts/auto_install_android.sh --plan --report /tmp/plan.txt
cat /tmp/plan.txt
```

`--plan` no instala nada: solo escribe el informe.

## 4. En el dispositivo

```bash
pkg install python git
git clone https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git
cd sc_autoinst_and_U4D543TY_C20
bash scripts/auto_install_android.sh --plan
cat inventory/plan.txt
```

Con `--apply` se instalan paquetes Termux y se abren las fichas de tienda. Cada
app de Play/F-Droid requiere confirmación manual en pantalla.

## 5. Perfil del dispositivo

Perfil de móvil: prioriza apps de usuario y paquetes Termux; mantiene margen de 512 MB. Evidencia: mDNS Android_U4D543TY.local + servicio _nearbypresence._tcp en el puerto 33051.

## 6. Espejo y release

1. GitHub → GitLab: `.github/workflows/mirror-to-gitlab.yml` (`GL_TOKEN` y `GITLAB_TOKEN`).
2. GitLab → GitHub: `.gitlab-ci.yml` (`GH_TOKEN`, enmascarado y no protegido para tags).
3. Manual: `scripts/mirror-to-github.sh` y `scripts/mirror-to-gitlab.sh`.
4. Release: `git tag v1.0.0 && git push --tags` + ZIP publicado.

## 7. Lo que NO hace

- No elude permisos de Android ni instala apps de usuario en silencio.
- No borra aplicaciones ni datos del dispositivo.
- No accede a otros equipos de la red.


## Apéndice: versión Windows (.NET)

1. Instala el SDK de .NET 10 y abre PowerShell en `dotnet/MirrorNet`.
2. Compila con `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Define `GITLAB_TOKEN` o `GH_TOKEN` y ejecuta `MirrorNet.exe --to=gitlab` o `--to=github`.
4. El programa comprueba cada código de salida de `git` y avisa si falla algo.


## Apéndice: Windows

1. Instala WSL2 con `wsl --install` y trabaja desde la distro Ubuntu.
2. Para sincronizar espejos desde PowerShell, define `GITLAB_TOKEN` o `GH_TOKEN` y ejecuta el `.ps1` correspondiente en `scripts/`.
3. Comprueba el resultado con `git status` y con `git ls-remote` en ambas plataformas.


## Apéndice: Android

1. Instala Termux desde F-Droid (no desde Google Play) y ejecuta `pkg update && pkg install git openssh`.
2. Clona el repositorio y entra en él: `git clone <url> && cd <repo>`.
3. Para sincronizar espejos desde el móvil, define `GITLAB_TOKEN` o `GH_TOKEN` y ejecuta `scripts/mirror-to-gitlab.termux.sh` o `scripts/mirror-to-github.termux.sh`.
4. Verifica con `git status`, `git ls-remote` y comprobando que los cambios aparecen en la otra plataforma.
