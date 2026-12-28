# soun-lab/workflows

Esteiras de CI/CD reutilizáveis da org `soun-lab`. Cada repositório tem só arquivos curtos que chamam estas workflows; corrigir a esteira aqui corrige em todos.

- Repositório **público** (no plano Free é o jeito de repositórios privados chamarem as workflows). Nada de nome de produto, projeto, conta ou chave nos arquivos: tudo vem de `inputs`, `vars` ou `secrets` de quem chama. O CI (`validar`) procura e barra.
- **Versão:** chame sempre `@v1`. Cada mudança ganha uma tag `v1.x.y`, e a tag `v1` anda junto enquanto nada quebrar. Mudança que quebra quem chama vira `v2`.
- Os secrets são do **repositório que chama** (cadastre com `scripts/cadastrar-secrets.sh` do `soun-lab/.github`).

## Workflows

### App Expo

| Workflow | Gatilho em quem chama | Inputs | Secrets |
| --- | --- | --- | --- |
| `app-auto-pr-release.yml` | `push` em `feature/**` | `app-dir` | `GH_PAT` |
| `app-auto-pr-release-develop.yml` | `push` em `release_V*` | — | `GH_PAT` |
| `app-ci.yml` | `pull_request` para `develop`, `release_V*`, `main` | `app-dir`, `node-version` (24), `run-tests`, `expo-doctor`, `web-export` (todos `true`) | — |
| `app-deploy-dev.yml` | `pull_request` `closed` no `develop` | `app-dir`, `node-version`, `eas-profile` (preview), `eas-environment` (preview), `env-key-name` (`EXPO_PUBLIC_ENV_KEY`), `tester-groups` (vazio) | `EXPO_TOKEN`, `GH_PAT`, `FIREBASE_TOKEN`, `FIREBASE_APP_ID_DEV`, `API_ENV_KEY_DEV` (opcional) |

Fluxo: `feature/FT-n` → `release_V<versão do package.json>` → `develop` (APK DEV) → `main`.

### API .NET

| Workflow | Gatilho em quem chama | Inputs | Secrets |
| --- | --- | --- | --- |
| `api-auto-pr-develop.yml` | `push` em `feature/**` | — | `GH_PAT` |
| `api-ci.yml` | `pull_request` (develop, release, main) e `push` em `feature/**`; e como job `testes` do deploy | `solution`, `openapi-file`, `emulator-dir`, `emulator-scripts`, `dotnet-version` (10.0.x), `node-version`, `java-version` | — |
| `api-deploy.yml` | `push` em `develop`, `release`, `main` (depois do job `testes`) | `service-name`, `image-name`, `artifact-repo`, `region`, `env-key-secret-dev/hom`, `panel-key-secret-dev/hom/prod`, `firebase-sa-secret`, `health-path`, `deploy-firestore` | `secrets: inherit` (ver abaixo) |
| `api-auto-promote.yml` | `workflow_run` do deploy, `completed`, em `develop` e `release` | — | `GH_PAT` |

Fluxo: `feature/FT-n` → `develop` (DEV) → `release` (HOM) → `main` (PROD).

Configuração do `api-deploy` no repositório que chama:

| Nome | Tipo | Para quê |
| --- | --- | --- |
| `GCP_PROJECT_DEV`, `GCP_PROJECT_HOM`, `GCP_PROJECT_PROD` | variável | Projeto de cada ambiente |
| `GCP_PROJECT` | variável | Projeto único, usado quando falta o do ambiente |
| `GCP_SA_KEY_<AMB>` ou `GCP_SA_KEY` | secret | JSON da service account de deploy |
| `FIREBASE_API_KEY_<AMB>` ou `FIREBASE_API_KEY` | secret | Chave web do Firebase |

Sem projeto para o ambiente, o deploy é pulado. Regras e índices do Firestore vão para o projeto do ambiente; se os ambientes dividem um projeto só, vão só com PROD.

### Genérico

| Workflow | Gatilho em quem chama | Inputs |
| --- | --- | --- |
| `base-ci.yml` | `pull_request` e `push` no `main` | `working-directory`, `node-version`, `install`, `lint`, `test` (vazio pula), `shellcheck` (true). Sempre roda o actionlint. |

### Jogos em Godot

| Workflow | Gatilho em quem chama | Inputs |
| --- | --- | --- |
| `godot-ci.yml` | `pull_request` e `push` | `project-path` (game), `godot-version` (4.7.2), `gdlint` (true), `gdtoolkit-version` (4.*), `test-dir` (res://tests; vazio pula), `export-preset` (vazio não exporta), `export-file`, `export-templates`, `artifact-name` (build), `artifact-retention-days` (3) |

- Roda só em runner Linux, inclusive o export para Windows: é o que menos consome da cota gratuita.
- O Godot e os templates são baixados do release oficial, com o SHA512 conferido, e ficam em cache.
- Do arquivo `.tpz` de templates (~1,3 GB), só os templates pedidos são extraídos.
- Os testes usam o gdUnit4, que precisa estar em `addons/gdUnit4` do projeto. O código 101 (passou com avisos) não falha o job.

## Exemplos

App (`.github/workflows/ci.yml`):

```yaml
name: ci
on:
  pull_request:
    branches: [develop, 'release_V*', main]
jobs:
  app:
    uses: soun-lab/workflows/.github/workflows/app-ci.yml@v1
    with:
      app-dir: meu-app
```

API (`.github/workflows/deploy.yml`):

```yaml
name: deploy
on:
  push:
    branches: [develop, release, main]
concurrency:
  group: deploy-${{ github.ref_name }}
  cancel-in-progress: false
jobs:
  testes:
    uses: soun-lab/workflows/.github/workflows/api-ci.yml@v1
    with:
      solution: MinhaApi.slnx
  deploy:
    needs: testes
    uses: soun-lab/workflows/.github/workflows/api-deploy.yml@v1
    with:
      service-name: minha-api
      image-name: minha-api
    secrets: inherit
```

API (`.github/workflows/auto-promote.yml`):

```yaml
name: auto-promote
on:
  workflow_run:
    workflows: [deploy]
    types: [completed]
    branches: [develop, release]
jobs:
  promote:
    uses: soun-lab/workflows/.github/workflows/api-auto-promote.yml@v1
    secrets:
      GH_PAT: ${{ secrets.GH_PAT }}
```

Jogo em Godot (`.github/workflows/ci.yml`), com o build Windows só no push:

```yaml
name: ci
on:
  pull_request:
    branches: [develop, main]
  push:
    branches: [develop, main]
jobs:
  godot:
    uses: soun-lab/workflows/.github/workflows/godot-ci.yml@v1
    with:
      project-path: game
      export-preset: ${{ github.event_name == 'push' && 'Windows Desktop' || '' }}
      export-file: export/windows/MeuJogo.exe
```

## Mandar o APK para os testadores

No Firebase, em App Distribution > Testadores e grupos, crie um grupo e coloque os e-mails nele. No repositório do app, passe o identificador do grupo:

```yaml
    uses: soun-lab/workflows/.github/workflows/app-deploy-dev.yml@v1
    with:
      app-dir: meu-app
      tester-groups: equipe
```

A cada release publicada em DEV, o Firebase manda um e-mail para o grupo com a versão e o que mudou (os commits `feat` e `fix`, sem o código do card). O grupo é conferido antes da build: se não existir, a esteira para sem gastar a cota do EAS; se estiver vazio, ela só avisa. Sem `tester-groups`, o APK sobe para o Firebase e ninguém é avisado.

Os testes desses passos rodam com `bash testes/app-deploy-dev.sh` (precisa de `jq` e `yq`).

## Nome do check para o ruleset

Um job que chama uma workflow aparece como `<job de quem chama> / <nome do job daqui>`. No exemplo de app acima, o check é `app / Lint, typecheck e testes`. Esse é o nome que vai no `proteger-repo.sh`.

## Publicar uma versão

1. PR para o `main` com o CI verde.
2. Depois do merge, tag da versão e a tag `v1` movida para o mesmo commit:

```bash
git tag v1.0.1 && git tag -f v1
git push origin v1.0.1 && git push -f origin v1
```

3. Anotar no `CHANGELOG.md`.
