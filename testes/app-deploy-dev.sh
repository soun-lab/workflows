#!/usr/bin/env bash
# Testa os passos do app-deploy-dev que cuidam dos testadores: a conferência dos grupos,
# o texto do que mudou e o envio. O código vem do próprio YAML, e o npx é de mentira:
# nada chama o Firebase nem o EAS.
#
# Uso: bash testes/app-deploy-dev.sh   (precisa de git, jq e yq)
set -uo pipefail

RAIZ=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORKFLOW="$RAIZ/.github/workflows/app-deploy-dev.yml"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
FALHAS=0

# Tira o `run` de um passo pelo nome, para testar o que roda de verdade.
passo() {
  NOME="$1" yq '.jobs.build-and-distribute.steps[] | select(.name == strenv(NOME)) | .run' "$WORKFLOW" > "$2"
  if [ ! -s "$2" ] || [ "$(cat "$2")" = null ]; then
    echo "FALHOU: não achei o passo '$1'"
    exit 1
  fi
}

# rodar <script>: em pasta limpa, como o runner (bash -e). Deixa SAIDA e CODIGO.
rodar() {
  SAIDA=$(cd "$PASTA" && PATH="$TMP/bin:$PATH" bash -e "$1" 2>&1)
  CODIGO=$?
}

ok() { echo "ok: $1"; }

falhou() {
  echo "FALHOU: $1"
  echo "  código: $CODIGO"
  echo "  saída: $SAIDA"
  FALHAS=$((FALHAS + 1))
}

tem() { grep -qF -- "$1" <<< "$SAIDA"; }

# O npx de mentira anota os argumentos, um por linha, e responde a lista de grupos.
mkdir -p "$TMP/bin"
cat > "$TMP/bin/npx" <<'NPX'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$CHAMADA"
if [ "$2" = appdistribution:groups:list ]; then
  [ "${LISTA_FALHA:-}" = 1 ] && exit 1
  cat "$GRUPOS_JSON"
fi
NPX
chmod +x "$TMP/bin/npx"

export RUNNER_TEMP="$TMP" CHAMADA="$TMP/chamada" GRUPOS_JSON="$TMP/resposta.json"
export FIREBASE_TOKEN=de-mentira FIREBASE_APP_ID_DEV=1:123456:android:abc
cat > "$GRUPOS_JSON" <<'JSON'
{ "status": "success", "result": { "groups": [
  { "name": "projects/123456/groups/equipe", "displayName": "Equipe", "testerCount": 3 },
  { "name": "projects/123456/groups/vazio", "displayName": "Vazio" }
] } }
JSON

echo "== Conferir os grupos de testadores"
passo "Conferir os grupos de testadores" "$TMP/grupos.sh"
PASTA="$TMP/grupos" && mkdir -p "$PASTA"

TESTER_GROUPS=equipe rodar "$TMP/grupos.sh"
if [ "$CODIGO" -eq 0 ] && ! tem "::"; then
  ok "grupo que existe passa, sem aviso"
else
  falhou "grupo que existe passa, sem aviso"
fi
if grep -qx 123456 "$CHAMADA"; then
  ok "pergunta pelo número do projeto, tirado do App ID"
else
  falhou "pergunta pelo número do projeto, tirado do App ID"
fi

TESTER_GROUPS=equip rodar "$TMP/grupos.sh"
if [ "$CODIGO" -ne 0 ] && tem "::error::" && tem "'equip'"; then
  ok "grupo que não existe para a esteira e diz qual é"
else
  falhou "grupo que não existe para a esteira e diz qual é"
fi

TESTER_GROUPS=vazio rodar "$TMP/grupos.sh"
if [ "$CODIGO" -eq 0 ] && tem "::warning::" && tem "'vazio'"; then
  ok "grupo vazio segue, com aviso"
else
  falhou "grupo vazio segue, com aviso"
fi

TESTER_GROUPS="equipe, vazio" rodar "$TMP/grupos.sh"
if [ "$CODIGO" -eq 0 ] && tem "'vazio'" && ! tem "::error::"; then
  ok "dois grupos com espaço depois da vírgula"
else
  falhou "dois grupos com espaço depois da vírgula"
fi

TESTER_GROUPS="equipe,outro" rodar "$TMP/grupos.sh"
if [ "$CODIGO" -ne 0 ] && tem "'outro'"; then
  ok "o segundo grupo também é conferido"
else
  falhou "o segundo grupo também é conferido"
fi

LISTA_FALHA=1 TESTER_GROUPS=equipe rodar "$TMP/grupos.sh"
if [ "$CODIGO" -ne 0 ] && tem "FIREBASE_TOKEN"; then
  ok "falha ao listar para a esteira"
else
  falhou "falha ao listar para a esteira"
fi

echo "== Escrever o que mudou"
passo "Escrever o que mudou" "$TMP/notas.sh"
PASTA="$TMP/repo" && mkdir -p "$PASTA"
g() { git -C "$PASTA" -c user.name=teste -c user.email=teste@exemplo.com -c commit.gpgsign=false "$@" > /dev/null 2>&1; }
g init -b develop
g commit --allow-empty -m "feat: já publicado (FT-1)"

release() { # <versão> <mensagens...>: cria a release e faz o merge no develop
  local versao=$1; shift
  g switch -c "release_V$versao"
  for mensagem in "$@"; do g commit --allow-empty -m "$mensagem"; done
  g switch develop
  g merge --no-ff -m "Merge pull request #9 from release_V$versao" "release_V$versao"
  export RELEASE_BRANCH="release_V$versao" MERGE_SHA
  MERGE_SHA=$(git -C "$PASTA" rev-parse HEAD)
}

release 1.1.0 "chore: abre a versão 1.1.0" "feat: aviso novo (FT-12)" "fix(tela): botão inteiro (FT-13)" \
  "fix(tela): botão inteiro (FT-13)" "docs: leia-me" "feat!: regra (nova) do jogo"
rodar "$TMP/notas.sh"
ESPERADO='Versão 1.1.0

- Aviso novo
- Botão inteiro
- Regra (nova) do jogo'
if [ "$CODIGO" -eq 0 ] && [ "$(cat "$PASTA/notas.txt")" = "$ESPERADO" ]; then
  ok "só feat e fix, sem código de card, sem repetir e sem o que já saiu"
else
  falhou "só feat e fix, sem código de card, sem repetir e sem o que já saiu"
fi

release 1.1.1 "chore: abre a versão 1.1.1" "ci: ajuste"
rodar "$TMP/notas.sh"
if [ "$CODIGO" -eq 0 ] && [ "$(cat "$PASTA/notas.txt")" = "Versão 1.1.1" ]; then
  ok "release sem feat nem fix fica só com a versão"
else
  falhou "release sem feat nem fix fica só com a versão"
fi

echo "== Distribuir pelo Firebase App Distribution"
passo "Distribuir pelo Firebase App Distribution" "$TMP/distribuir.sh"

TESTER_GROUPS="equipe,vazio" rodar "$TMP/distribuir.sh"
if [ "$CODIGO" -eq 0 ] && grep -qx -- "--groups" "$CHAMADA" && grep -qx "equipe,vazio" "$CHAMADA" \
  && grep -qx "app-dev.apk" "$CHAMADA" && grep -qx "notas.txt" "$CHAMADA"; then
  ok "com grupo, o envio leva os grupos e o texto"
else
  falhou "com grupo, o envio leva os grupos e o texto"
fi

TESTER_GROUPS="" rodar "$TMP/distribuir.sh"
if [ "$CODIGO" -eq 0 ] && grep -qx "app-dev.apk" "$CHAMADA" && ! grep -qx -- "--groups" "$CHAMADA"; then
  ok "sem grupo, sobe o APK sem avisar ninguém"
else
  falhou "sem grupo, sobe o APK sem avisar ninguém"
fi

echo
if [ "$FALHAS" -gt 0 ]; then
  echo "$FALHAS teste(s) falharam."
  exit 1
fi
echo "Todos passaram."
