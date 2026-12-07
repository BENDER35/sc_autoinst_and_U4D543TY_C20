# Mirror Status
- GitHub: https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20
- GitLab: https://gitlab.com/BENDER_5000/sc_autoinst_and_U4D543TY_C20

This project is mirrored between GitHub and GitLab for backup and accessibility.


Misma estructura que los autoinstaladores `sc_autoinst_*_C20`, aplicada a un
**dispositivo Android concreto de la red local**: Android_U4D543TY (192.168.1.25).

- **Tipo:** móvil Android
- **MAC:** `62:e6:95:2f:b6:40`
- **Evidencia de detección:** mDNS Android_U4D543TY.local + servicio _nearbypresence._tcp en el puerto 33051
- **Perfil:** móvil — Perfil de móvil: prioriza apps de usuario y paquetes Termux; mantiene margen de 512 MB.

**Idiomas:** [Español](README.md) · [English](README_EN.md) · [Asturianu](README_AST.md)

**Espejos:** [GitHub](https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20) · [GitLab](https://gitlab.com/BENDER_5000/sc_autoinst_and_U4D543TY_C20) · [Cómo funciona el espejo](docs/MIRROR.md)

---

## Qué hace

1. **Inventario.** [`inventory/apps.json`](inventory/apps.json) traduce las
   897 aplicaciones detectadas en el PC de origen a equivalentes Android.
2. **Catálogo.** [`catalog/mapping.tsv`](catalog/mapping.tsv) contiene 138
   reglas de equivalencia (`play`, `fdroid`, `termux`, `apk`, `search`, `none`).
3. **Dispositivo.** [`inventory/dispositivo.json`](inventory/dispositivo.json)
   guarda IP, MAC, tipo y evidencia del descubrimiento pasivo.
4. **Plan seguro.** `scripts/auto_install_android.sh --plan` calcula espacio,
   API mínima y tiendas disponibles **sin instalar ni abrir nada**.
5. **Aplicación opcional.** `--apply` instala paquetes Termux y abre las fichas
   de las apps de tienda para que confirmes manualmente.
6. **Espejo y release.** GitHub ⇄ GitLab automático y release con ZIP.

## Inicio rápido

### En el PC (regenerar inventario)

```bash
python3 scripts/generar_inventario.py
python3 tools/verify_catalog.py catalog/mapping.tsv
```

### En el dispositivo (Termux)

```bash
pkg install python git
git clone https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git
cd sc_autoinst_and_U4D543TY_C20
bash scripts/auto_install_android.sh --plan
cat inventory/plan.txt
```

Para aplicar (siempre con confirmación de las apps de tienda):

```bash
bash scripts/auto_install_android.sh --apply
bash scripts/auto_install_android.sh --apply --yes
bash scripts/auto_install_android.sh --verify
```

| Opción | Descripción |
|---|---|
| `--inventory ARCHIVO` | Inventario JSON de entrada. |
| `--plan` | Modo seguro por defecto: solo informe. |
| `--apply` | Instala paquetes Termux y abre fichas de tienda. |
| `--verify` | Comprueba paquetes instalados. |
| `--report ARCHIVO` | Ruta del informe. |
| `--offline-dir DIR` | APKs locales. |
| `--open-limit N` | Máximo de páginas abiertas (10 por defecto). |
| `--min-free-mb N` | Margen libre (512 MB por defecto). |
| `--target PATH` | Ruta cuyo filesystem se mide. |

## Límites

Android no permite instalar apps de usuario en silencio sin permisos de sistema.
El script **nunca elude esa restricción**: abre las fichas y deja los enlaces en
`inventory/plan.txt`. Los tamaños son estimaciones.

## Estructura

```text
catalog/mapping.tsv              138 reglas Linux -> Android
inventory/apps.json              897 apps mapeadas
inventory/dispositivo.json       Android_U4D543TY (192.168.1.25)
inventory/resumen.txt            Resumen legible
inventory/plan.txt               Informe de ejemplo
scripts/auto_install_android.sh  Planificar / aplicar / verificar
scripts/generar_inventario.py    Regenerar inventario en Linux
scripts/mirror-to-*.*            Espejo manual GitHub ⇄ GitLab
tools/verify_catalog.py          Validación del catálogo
docs/                            Guías ES/EN/AST y mirror
```

## Licencia

MIT. Consulta [`LICENSE`](LICENSE).


## Versión Windows (.NET)

El espejo también está implementado en C#/.NET 10 en `dotnet/MirrorNet`:

```powershell
cd dotnet\MirrorNet
dotnet publish -c Release -r win-x64 --self-contained false
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=gitlab
$env:GH_TOKEN = "tu-token-de-github"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=github
```

Los repositorios de destino ya vienen configurados en `mirror.json`; también puedes indicarlos con `--repo=owner/name.git`.


## Uso en Windows

- **WSL2 (recomendado):** `wsl --install`, después abre Ubuntu y ejecuta los scripts `.sh` como en Linux.
- **PowerShell nativo:** los scripts de espejo tienen versión `.ps1` en `scripts/`:

```powershell
$env:GITLAB_TOKEN = "tu-token-de-gitlab"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "tu-token-de-github"
.\scripts\mirror-to-github.ps1
```

- Si el script principal solo existe en Bash, ejecútalo desde WSL o Git Bash.


## Uso en Android

- **Termux (recomendado):** instala Termux desde F-Droid y ejecuta `pkg update && pkg install git openssh`; después clona el repositorio con `git clone <url>`.
- **Scripts de espejo para Termux:** están en `scripts/` con el sufijo `.termux.sh`:

```bash
export GITLAB_TOKEN="tu-token-de-gitlab"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="tu-token-de-github"
./scripts/mirror-to-github.termux.sh
```

- Los scripts `.sh` originales también funcionan en Termux. Si alguna herramienta requiere escritorio, usa `proot-distro install ubuntu`.
