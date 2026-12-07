# Teaching guide — Android_U4D543TY Android autoinstaller

Companion to [`sc_autoinst_and_U4D543TY_C20`](README.md) for **Android_U4D543TY** (192.168.1.25, móvil Android).

## 1. Goal

Learn to move software from a Linux PC to an Android device safely, checking
storage, Android API, CPU architecture and available stores first.

## 2. Pieces

| File | Purpose |
|---|---|
| `scripts/generar_inventario.py` | Inventories the PC and maps to Android. |
| `catalog/mapping.tsv` | 138 mapping rules. |
| `inventory/apps.json` | 897 mapped applications. |
| `inventory/dispositivo.json` | Device network data (62:e6:95:2f:b6:40). |
| `scripts/auto_install_android.sh` | Plan, apply and verify. |
| `tools/verify_catalog.py` | Validates the catalog without installing. |
| `scripts/mirror-to-*` / `.github/workflows/` | GitHub ⇄ GitLab mirror. |

## 3. Safe first run

```bash
python3 tools/verify_catalog.py catalog/mapping.tsv
bash scripts/auto_install_android.sh --plan --report /tmp/plan.txt
cat /tmp/plan.txt
```

`--plan` installs nothing.

## 4. On the device

```bash
pkg install python git
git clone https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git
cd sc_autoinst_and_U4D543TY_C20
bash scripts/auto_install_android.sh --plan
```

`--apply` installs Termux packages and opens store pages. Play/F-Droid apps
always need manual confirmation.

## 5. Device profile

Phone profile: prioritizes user apps and Termux packages; keeps a 512 MB margin. Evidence: mDNS Android_U4D543TY.local + servicio _nearbypresence._tcp en el puerto 33051.

## 6. What it does NOT do

It never bypasses Android permissions, deletes apps/data, or accesses other
machines on the network.


## Appendix: Windows (.NET) version

1. Install the .NET 10 SDK and open PowerShell in `dotnet/MirrorNet`.
2. Publish with `dotnet publish -c Release -r win-x64 --self-contained false`.
3. Set `GITLAB_TOKEN` or `GH_TOKEN` and run `MirrorNet.exe --to=gitlab` or `--to=github`.
4. The program checks every `git` exit code and reports failures.


## Appendix: Android

1. Install Termux from F-Droid (not Google Play) and run `pkg update && pkg install git openssh`.
2. Clone the repository: `git clone <url> && cd <repo>`.
3. To sync mirrors from your phone, set `GITLAB_TOKEN` or `GH_TOKEN` and run `scripts/mirror-to-gitlab.termux.sh` or `scripts/mirror-to-github.termux.sh`.
4. Verify with `git status`, `git ls-remote` and by checking the changes on the other platform.
