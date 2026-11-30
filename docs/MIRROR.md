# Espejo bidireccional GitHub ↔ GitLab

Este repositorio vive en dos plataformas y se sincroniza automáticamente en
**ambos sentidos**:

| Plataforma | Repositorio | Rama |
|---|---|---|
| GitHub (origen) | `BENDER35/sc_autoinst_and_U4D543TY_C20` | `main` |
| GitLab (espejo) | `BENDER_5000/sc_autoinst_and_U4D543TY_C20` | `main` |

## Cómo funciona

1. Un push a `main` dispara los trabajos de GitHub Actions:
   - `.github/workflows/mirror-to-gitlab.yml` (fusiona y añade un marker `[skip mirror]`).
   - `.github/workflows/mirror-estandar.yml` (empuja ramas y etiquetas).
2. GitLab CI ejecuta `.gitlab-ci.yml`: valida el catálogo y replica a GitHub.
3. Los commits generados por el espejo llevan `[skip mirror]` o `[mirror-skip]`
   para evitar bucles.
4. Ante divergencias se usa `git merge`, nunca `--force` (las ramas protegidas
   de GitLab no admiten force push).

## Credenciales

| Secreto | Dónde | Uso |
|---|---|---|
| `GL_TOKEN` y `GITLAB_TOKEN` | Secrets de GitHub Actions | Token de GitLab con permiso de escritura. |
| `GH_TOKEN` | Variable enmascarada de GitLab CI (no protegida, para pipelines de tags) | Token de GitHub con ámbitos `repo` y `workflow`. |

La clave nunca se guarda en el repositorio.

### Configurar las credenciales

```bash
# Token de GitLab desde la configuración de glab
GL_TOKEN="$(python3 -c "import re;print(re.search(r'^\s*token:\s*(\S+)',open('$HOME/.config/glab-cli/config.yml').read(),re.M).group(1))")"

# GitLab -> GitHub secrets (GitHub Actions)
printf '%s' "$GL_TOKEN" | gh secret set GL_TOKEN -R BENDER35/sc_autoinst_and_U4D543TY_C20
printf '%s' "$GL_TOKEN" | gh secret set GITLAB_TOKEN -R BENDER35/sc_autoinst_and_U4D543TY_C20

# GitHub -> GitLab variable (GitLab CI)
gh auth token | glab variable set GH_TOKEN -R BENDER_5000/sc_autoinst_and_U4D543TY_C20 --masked
```

> No uses `--protected`: los tags no se consideran protegidos por defecto y el
> espejo de etiquetas necesita leer `GH_TOKEN`.
>
> `glab auth token` no está disponible en todas las versiones de `glab`; por eso
> se lee directamente `$HOME/.config/glab-cli/config.yml`.

## Verificación manual

### Igualdad de hashes

```bash
git fetch origin main && git fetch gitlab main
test "$(git rev-parse origin/main)" = "$(git rev-parse gitlab/main)" \
  && echo "ESPEJO OK"
```

### GitHub → GitLab

```bash
git push origin main
gh run watch
git ls-remote https://gitlab.com/BENDER_5000/sc_autoinst_and_U4D543TY_C20.git refs/heads/main
```

### GitLab → GitHub

```bash
git push gitlab main
glab ci status
git ls-remote https://github.com/BENDER35/sc_autoinst_and_U4D543TY_C20.git refs/heads/main
```

## Estado de la verificación

- [ ] Repositorios creados en GitHub y GitLab
- [ ] Secrets `GL_TOKEN` y `GITLAB_TOKEN` configurados en GitHub Actions
- [ ] Variable `GH_TOKEN` configurada en GitLab CI
- [ ] Push de prueba GitHub → GitLab
- [ ] Push de prueba GitLab → GitHub
- [ ] Hashes finales iguales en `main`

## Recuperación

Si los repositorios divergen y el merge automático falla:

```bash
git fetch origin main && git fetch gitlab main
git checkout -b fix-mirror origin/main
git merge gitlab/main
# resolver conflictos, commit y push a ambos lados
git push origin fix-mirror:main
git push gitlab fix-mirror:main
```
