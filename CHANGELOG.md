# Changelog

## v1.0.0

Primeira versão (FT-134), a partir das esteiras que cada repositório copiava à mão.

- App: `app-auto-pr-release`, `app-auto-pr-release-develop`, `app-ci`, `app-deploy-dev`.
- API: `api-auto-pr-develop`, `api-auto-promote`, `api-ci`, `api-deploy` (projeto por ambiente, com volta para o projeto único).
- Genérico: `base-ci`.
- Mudanças em relação às cópias:
  - nenhum nome de repositório, conta ou projeto escrito; tudo por `$GITHUB_REPOSITORY`, inputs, `vars` e `secrets`;
  - PRs automáticos da API passam a usar o `GH_PAT` (PR aberto pelo `GITHUB_TOKEN` não dispara o CI);
  - `actions/checkout@v7`, `setup-node@v7`, `setup-dotnet@v6`, `setup-java@v6`, `google-github-actions/auth@v3` e `setup-gcloud@v3`;
  - a cópia da env key para o EAS ficou opcional e o nome da variável virou input.
