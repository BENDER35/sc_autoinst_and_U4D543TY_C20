# Autoinstalador Android — Android_U4D543TY (`sc_autoinst_and_U4D543TY_C20`)

La mesma estructura que los autoinstaladores `sc_autoinst_*_C20`, aplicada a un
**dispositivu Android concretu de la rede llocal**: Android_U4D543TY (192.168.1.25).

- **Tipu:** móvil Android
- **MAC:** `62:e6:95:2f:b6:40`
- **Evidencia:** mDNS Android_U4D543TY.local + servicio _nearbypresence._tcp en el puerto 33051
- **Perfil:** móvil — Perfil de móvil: prioriza apps d'usuariu y paquetes Termux; caltién 512 MB de marxe.

**Idiomas:** [Español](README.md) · [English](README_EN.md) · [Asturianu](README_AST.md)

**Espejos:** [GitHub](https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20) · [GitLab](https://gitlab.com/BENDER_5000/sc_autoinst_and_U4D543TY_C20) · [Cómo funciona el espejo](docs/MIRROR.md)

## Qué fai

1. **Inventariu.** [`inventory/apps.json`](inventory/apps.json) traduz les
   897 aplicaciones del PC d'orixe a equivalentes Android.
2. **Catálogu.** [`catalog/mapping.tsv`](catalog/mapping.tsv) tien 138
   regles d'equivalencia.
3. **Dispositivu.** [`inventory/dispositivo.json`](inventory/dispositivo.json)
   guarda IP, MAC, tipu y evidencia del descubrimientu pasivu.
4. **Plan seguru.** `--plan` calcula espaciu, API y tiendes **ensin instalar nada**.
5. **Aplicación opcional.** `--apply` instala paquetes Termux y abre les fichs
   de tienda pa confirmación manual.

## Usu rápidu

```bash
python3 tools/verify_catalog.py catalog/mapping.tsv
pkg install python git
git clone https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git
cd sc_autoinst_and_U4D543TY_C20
bash scripts/auto_install_android.sh --plan
```

Android nun permite instalar apps d'usuariu de forma silenciosa. El script
nun saltar esa restricción.

## Llicencia

MIT. Mira [`LICENSE`](LICENSE).


## Versión de Windows (.NET)

L’espeyu tamién ta implementáu en C#/.NET 10 en `dotnet/MirrorNet`:

```powershell
cd dotnet\MirrorNet
dotnet publish -c Release -r win-x64 --self-contained false
$env:GITLAB_TOKEN = "el-to-token-de-gitlab"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=gitlab
$env:GH_TOKEN = "el-to-token-de-github"
.\bin\Release\net10.0\win-x64\publish\MirrorNet.exe --to=github
```

Los repositorios de destino vienen configuraos en `mirror.json`; tamién puedes indicar `--repo=owner/name.git`.


## Usu en Windows

- **WSL2 (recomendáu):** executar `wsl --install`, abrir Ubuntu y executar los scripts `.sh` como en Linux.
- **PowerShell nativu:** los scripts d’espeyu tienen versión `.ps1` en `scripts/`:

```powershell
$env:GITLAB_TOKEN = "el-to-token-de-gitlab"
.\scripts\mirror-to-gitlab.ps1
$env:GH_TOKEN = "el-to-token-de-github"
.\scripts\mirror-to-github.ps1
```

- Si’l script principal ye solo Bash, executalu dende WSL o Git Bash.


## Usu n'Android

- **Termux (recomendáu):** instala Termux dende F-Droid y executa `pkg update && pkg install git openssh`; dempués clona’l repositoriu con `git clone <url>`.
- **Scripts d’espeyu pa Termux:** tan en `scripts/` col sufixu `.termux.sh`:

```bash
export GITLAB_TOKEN="el-to-token-de-gitlab"
./scripts/mirror-to-gitlab.termux.sh
export GH_TOKEN="el-to-token-de-github"
./scripts/mirror-to-github.termux.sh
```

- Los scripts `.sh` orixinales tamién funcionen en Termux. Si una ferramienta rique escritoriu, usa `proot-distro install ubuntu`.
