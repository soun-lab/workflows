# Changelog

## v1.3.0

- `app-deploy-dev` (FT-195):
  - novo input opcional `tester-groups`: os grupos do Firebase App Distribution que recebem o APK por e-mail. Vazio, o padrão, ninguém é avisado, como antes. Os grupos são conferidos antes da build;
  - o texto da versão no Firebase passa a ser o que mudou (commits `feat` e `fix`), no lugar do nome da branch e do commit. Isso vale para todos, com ou sem grupo.
- O `validar` testa esses passos com `testes/app-deploy-dev.sh`.

## v1.2.0

- `api-deploy`: novos inputs opcionais `panel-key-secret-dev`, `panel-key-secret-hom` e `panel-key-secret-prod` (FT-190). Com o nome de um secret, a API recebe a chave como `Panel__Key`. Vazio, o padrão, nada muda.

## v1.1.0

- Novo `godot-ci` (FT-145) para jogos em Godot 4:
  - lint com o gdlint e import do projeto, que falha em erro de script;
  - testes do gdUnit4;
  - export opcional como artefato, com retenção curta.
- O Godot e os templates vêm do release oficial, com o SHA512 conferido e cache. Do `.tpz`, só os templates pedidos são extraídos.
- Tudo roda em runner Linux, inclusive o export para Windows.
- O `validar` ganhou o autoteste `godot-ci`, com um projeto mínimo em `testes/godot`.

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
