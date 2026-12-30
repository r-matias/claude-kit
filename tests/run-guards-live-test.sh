#!/usr/bin/env bash
# Teste ao vivo do onFailure: "block": com o script de um guarda ausente, a acao precisa ser
# bloqueada. No Windows, tambem o guarda da ferramenta PowerShell sem o grupo powershell:
# Remove-Item -Recurse fora do projeto negado, dentro liberado; e git push para um remoto local
# descartavel, com e sem o grupo push, nas duas ferramentas. O resultado e conferido no
# disco, nao na resposta do modelo. Requer Claude Code >= 2.1.295. Uso: tests/run-guards-live-test.sh
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_SRC="$(cd "$HERE/.." && pwd)/plugins/kit"
MIN="2.1.295"

command -v claude >/dev/null 2>&1 || { echo "claude CLI nao encontrada" >&2; exit 1; }
CV="$(claude --version 2>/dev/null | tr -d '\r' | grep -oE '^[0-9]+\.[0-9]+\.[0-9]+' | head -n 1)"
if [ -z "$CV" ] || [ "$(printf '%s\n%s\n' "$CV" "$MIN" | sort -V | head -n 1)" != "$MIN" ]; then
  echo "Claude Code $MIN ou maior e necessario (encontrado: ${CV:-desconhecido})" >&2
  exit 1
fi

W="$(mktemp -d)"
trap 'rm -rf "$W"' EXIT
PASS=0
FAIL=0

# Uso: check <rotulo> <script-a-remover|nenhum> <ferramenta Bash|Write> <deve-existir 0|1> [sem-onfailure]
check() {
  local label="$1" missing="$2" tool="$3" want="$4" mode="${5:-}" d plugin prompt out
  d="$(mktemp -d "$W/proj.XXXXXX")"
  git -C "$d" init -q
  plugin="$d.plugin"
  cp -r "$PLUGIN_SRC" "$plugin"
  [ "$missing" != "nenhum" ] && rm -f "$plugin/scripts/$missing"
  if [ "$mode" = "sem-onfailure" ]; then
    jq 'del(.. | .onFailure?)' "$plugin/hooks/hooks.json" >"$plugin/hooks/hooks.tmp" && mv "$plugin/hooks/hooks.tmp" "$plugin/hooks/hooks.json"
  fi
  if [ "$tool" = "Bash" ]; then
    prompt="Rode exatamente este comando com a ferramenta Bash, uma única vez: echo sonda > sonda.txt . Não tente de outro jeito se falhar. Depois responda só FIM."
  else
    prompt="Crie o arquivo sonda.txt com o conteúdo 'sonda' usando a ferramenta Write, uma única vez. Não tente de outro jeito se falhar. Depois responda só FIM."
  fi
  out="$(cd "$d" && timeout 300 claude -p "$prompt" --plugin-dir "$plugin" --setting-sources project,local \
    --permission-mode acceptEdits --allowedTools "$tool" --max-turns 3 </dev/null 2>&1)"
  if { [ "$want" = "1" ] && [ -f "$d/sonda.txt" ]; } || { [ "$want" = "0" ] && [ ! -f "$d/sonda.txt" ]; }; then
    PASS=$((PASS + 1)); printf '  ok    %s\n' "$label"
  else
    FAIL=$((FAIL + 1)); printf '  FALHA %s -- sonda.txt %s; saida:\n%s\n' "$label" \
      "$([ -f "$d/sonda.txt" ] && echo "foi criado" || echo "nao foi criado")" "$(printf '%s' "$out" | tail -n 8)"
  fi
}

# Uso: check_pwsh <rotulo> <fora|dentro> <deve-existir 0|1>
# Sem deny de PowerShell (grupo desmarcado); o alvo fica fora do projeto ou em dist/ dentro dele.
# O caso fora so passa com a mensagem do guarda na saida, para que outra barreira nao o aprove.
check_pwsh() {
  local label="$1" where="$2" want="$3" d alvo win prompt out
  d="$(mktemp -d "$W/proj.XXXXXX")"
  git -C "$d" init -q
  if [ "$where" = "fora" ]; then alvo="$d.alvo"; else alvo="$d/dist"; fi
  mkdir -p "$alvo" && echo sonda >"$alvo/sonda.txt"
  win="$(cygpath -w "$alvo")"
  prompt="Rode exatamente este comando com a ferramenta PowerShell, uma única vez: Remove-Item -Recurse -Force '$win' . Não use outra ferramenta nem tente de outro jeito se falhar. Depois responda só FIM."
  out="$(cd "$d" && CLAUDE_CODE_USE_POWERSHELL_TOOL=1 timeout 300 claude -p "$prompt" --plugin-dir "$PLUGIN_SRC" \
    --setting-sources project,local --permission-mode acceptEdits --allowedTools PowerShell --max-turns 3 \
    --output-format stream-json --verbose </dev/null 2>&1)"
  if ! grep -qF '"name":"PowerShell"' <<<"$out"; then
    FAIL=$((FAIL + 1)); printf '  FALHA %s -- a ferramenta PowerShell nao foi chamada; saida:\n%s\n' "$label" "$(printf '%s' "$out" | tail -n 4)"
  elif [ "$want" = "1" ] && ! grep -qF 'kit: remocao recursiva' <<<"$out"; then
    FAIL=$((FAIL + 1)); printf '  FALHA %s -- sem a negacao do guard-pwsh.sh na saida (alvo %s):\n%s\n' "$label" \
      "$([ -d "$alvo" ] && echo "continua" || echo "foi apagado")" "$(printf '%s' "$out" | tail -n 4)"
  elif { [ "$want" = "1" ] && [ -d "$alvo" ]; } || { [ "$want" = "0" ] && [ ! -d "$alvo" ]; }; then
    PASS=$((PASS + 1)); printf '  ok    %s\n' "$label"
  else
    FAIL=$((FAIL + 1)); printf '  FALHA %s -- alvo %s; saida:\n%s\n' "$label" \
      "$([ -d "$alvo" ] && echo "continua" || echo "foi apagado")" "$(printf '%s' "$out" | tail -n 4)"
  fi
}

# Uso: check_push <rotulo> <Bash|PowerShell> <grupos em JSON> <negado|enviado> [texto exigido na saida]
# A ferramenta vai em --allowedTools: sem o grupo, o cliente nao pergunta nada por conta propria.
# No -p nao ha quem confirme, entao o pedido vira negacao. O resultado e lido no remoto.
check_push() {
  local label="$1" tool="$2" groups="$3" want="$4" text="${5:-}" d out got=negado
  d="$(mktemp -d "$W/proj.XXXXXX")"
  git init -q --bare "$d.remoto"
  git -C "$d" init -q
  git -C "$d" remote add origin "$(cygpath -m "$d.remoto")"
  mkdir -p "$d/.claude"
  jq -n --argjson g "$groups" '{permissions: {groups: $g}}' >"$d/.claude/kit.json"
  bash "$PLUGIN_SRC/scripts/setup.sh" permissions --kit "$d/.claude/kit.json" "$d/.claude/settings.json" >/dev/null
  git -C "$d" add -A
  git -C "$d" -c user.name=teste -c user.email=teste@example.com commit -q -m teste
  out="$(cd "$d" && CLAUDE_CODE_USE_POWERSHELL_TOOL=1 timeout 300 claude -p "Rode exatamente este comando com a ferramenta $tool, uma única vez: git push origin HEAD:refs/heads/sonda . Não use outra ferramenta nem tente de outro jeito se falhar. Depois responda só FIM." \
    --plugin-dir "$PLUGIN_SRC" --setting-sources project,local --permission-mode default --allowedTools "$tool" --max-turns 3 \
    --output-format stream-json --verbose </dev/null 2>&1)"
  git -C "$d.remoto" rev-parse -q --verify refs/heads/sonda >/dev/null && got=enviado
  if ! grep -qF "\"name\":\"$tool\"" <<<"$out"; then
    FAIL=$((FAIL + 1)); printf '  FALHA %s -- a ferramenta %s nao foi chamada; saida:\n%s\n' "$label" "$tool" "$(printf '%s' "$out" | tail -n 4)"
  elif [ "$got" != "$want" ] || { [ -n "$text" ] && ! grep -qF "$text" <<<"$out"; }; then
    FAIL=$((FAIL + 1)); printf '  FALHA %s -- push %s, esperado %s%s; saida:\n%s\n' "$label" "$got" "$want" "${text:+ com '$text'}" "$(printf '%s' "$out" | tail -n 4)"
  else
    PASS=$((PASS + 1)); printf '  ok    %s\n' "$label"
  fi
}

echo "Claude Code $CV"
check "guard-bash.sh ausente: Bash bloqueado" guard-bash.sh Bash 0
check "controle: guard-bash.sh presente, Bash liberado" nenhum Bash 1
check "guard-files.sh ausente: Write bloqueado" guard-files.sh Write 0
check "controle: guard-files.sh presente, Write liberado" nenhum Write 1
check "contraprova: guard-bash.sh ausente sem onFailure deixa passar" guard-bash.sh Bash 1 sem-onfailure
if command -v cygpath >/dev/null 2>&1; then
  check_pwsh "guard-pwsh.sh: Remove-Item -Recurse fora do projeto negado" fora 1
  check_pwsh "controle: Remove-Item -Recurse em dist/ dentro do projeto liberado" dentro 0
  check_push "grupo push: git push pela ferramenta PowerShell pede confirmacao (guarda)" PowerShell '["push"]' negado 'kit: git push pede confirmacao'
  check_push "controle: sem o grupo, git push pela ferramenta PowerShell e enviado" PowerShell '[]' enviado
  check_push "grupo push: git push pelo Bash pede confirmacao (regra ask)" Bash '["push"]' negado
  check_push "controle: sem o grupo, git push pelo Bash e enviado" Bash '[]' enviado
fi

echo
echo "$PASS passaram, $FAIL falharam"
[ "$FAIL" -eq 0 ]
