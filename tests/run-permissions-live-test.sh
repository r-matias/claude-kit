#!/usr/bin/env bash
# Teste ao vivo das regras de permissao que o kit usa, com um plugin minimo (tests/permissions/plugin):
# - allowed-tools de skill com Bash(bash "${CLAUDE_PLUGIN_ROOT}/...") e com ${CLAUDE_SKILL_DIR}/../.. liberam o script;
# - Read(${CLAUDE_PLUGIN_ROOT}/**) libera a leitura de arquivo do plugin fora do projeto;
# - sem allowed-tools, o mesmo Bash e o mesmo Read sao negados (controle);
# - o allowed-tools real de map e drift, so com Edit(caminho), libera Write e Edit nos arquivos deles,
#   inclusive em repositorio filho; destino alheio e negado e .claude/ segue pedindo confirmacao;
# - o allowed-tools real do execute carrega a consulta de branch, inclusive sem commits, e nao cria branch;
# - o allowed-tools real do init nao instala nada, e /kit:init cancelado nao instala nem grava
#   (npm e go simulados na frente do PATH);
# - Agent(<plugin>:<agent>) em permissions.deny bloqueia o subagent; Agent(<agent>) sem o prefixo nao.
# Roda em modo default, em que pedido de permissao no -p vira negacao. Custa algumas sessoes curtas.
# Uso: tests/run-permissions-live-test.sh [--keep]
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN="$HERE/permissions/plugin"
KEEP=0
[ "${1:-}" = "--keep" ] && KEEP=1

command -v claude >/dev/null 2>&1 || { echo "claude CLI nao encontrada" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "jq nao encontrado" >&2; exit 1; }

W="$(mktemp -d)"
# Copia do plugin de teste com uma skill de escrita para cada allowed-tools do kit.
cp -r "$PLUGIN" "$W/plugin"
PLUGIN="$W/plugin"
for sk in map drift; do
  mkdir -p "$PLUGIN/skills/write$sk"
  {
    printf -- '---\nname: write%s\ndescription: Teste de escrita com o allowed-tools do %s.\ndisable-model-invocation: true\n' "$sk" "$sk"
    tr -d '\r' <"$HERE/../plugins/kit/skills/$sk/SKILL.md" | grep -m 1 '^allowed-tools:'
    printf -- '---\n'
    cat "$HERE/permissions/write-$sk.md"
  } >"$PLUGIN/skills/write$sk/SKILL.md"
done
for sk in execute init; do
  mkdir -p "$PLUGIN/skills/run$sk"
  {
    printf -- '---\nname: run%s\ndescription: Teste de comandos com o allowed-tools do %s.\ndisable-model-invocation: true\n' "$sk" "$sk"
    tr -d '\r' <"$HERE/../plugins/kit/skills/$sk/SKILL.md" | grep -m 1 '^allowed-tools:'
    printf -- '---\n'
    cat "$HERE/permissions/run-$sk.md"
  } >"$PLUGIN/skills/run$sk/SKILL.md"
done
cp "$HERE/../plugins/kit/scripts/wave-base.sh" "$PLUGIN/scripts/"
# Instaladores simulados: so registram a chamada. Se o PATH da sessao os ignorar, o npm e o go de
# verdade ficam sem rede e com destino temporario.
mkdir -p "$W/bin" "$W/prefix"
for b in npm go; do
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" "%s $*" >>"$KIT_FAKE_LOG"\n' "$b" >"$W/bin/$b"
  chmod +x "$W/bin/$b"
done
export npm_config_prefix="$W/prefix" npm_config_offline=true GOPROXY=off GOBIN="$W/prefix"
PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); printf '  ok    %s\n' "$1"; }
ko() { FAIL=$((FAIL + 1)); printf '  FALHA %s -- %s\n' "$1" "$2"; }

# Uso: run_claude <pasta> <saida> <prompt> [max-turns] [opcoes do claude...]
run_claude() {
  mkdir -p "$1"
  git -C "$1" init -q >/dev/null 2>&1
  (cd "$1" && export PATH="$W/bin:$PATH" KIT_FAKE_LOG="$W/$(basename "$1").log" && timeout 300 claude -p "$3" --plugin-dir "$PLUGIN" --setting-sources project,local \
    --permission-mode default --model haiku --max-turns "${4:-6}" --output-format stream-json --verbose "${@:5}" </dev/null >"$2" 2>&1)
}
result_of() { grep '"type":"result"' "$1" | tail -n 1 | jq -r '.result // empty' 2>/dev/null; }
denied() { grep '"type":"result"' "$1" | tail -n 1 | jq -e --arg t "$2" '[.permission_denials[]?.tool_name] | index($t) != null' >/dev/null 2>&1; }

# Uso: ran|denied_cmd <saida> <trecho do comando>: a sessao chamou o Bash com ele; o pedido foi negado.
ran() {
  grep '"type":"assistant"' "$1" | jq -e -s --arg c "$2" \
    '[.[].message.content[]? | select(.type == "tool_use" and .name == "Bash") | .input.command // "" | contains($c)] | any' >/dev/null 2>&1
}
denied_cmd() {
  grep '"type":"result"' "$1" | tail -n 1 | jq -e --arg c "$2" '[.permission_denials[]?.tool_input.command // "" | contains($c)] | any' >/dev/null 2>&1
}
# Uso: check_cmd <sessao> <liberado|negado> <trecho do comando>
check_cmd() {
  local out="$W/$1.json" name="$1: $3 $2"
  if ! ran "$out" "$3"; then ko "$name" "a sessao nao tentou: $(result_of "$out" | head -c 200)"
  elif [ "$2" = "negado" ]; then denied_cmd "$out" "$3" && ok "$name" || ko "$name" "$(result_of "$out" | head -c 300)"
  else ! denied_cmd "$out" "$3" && ok "$name" || ko "$name" "$(result_of "$out" | head -c 300)"; fi
}
snapshot() { (cd "$1" && find . -path ./.git/objects -prune -o -type f -print | LC_ALL=C sort | tr '\n' '\0' | xargs -0 cksum); }

# O file_path vem absoluto ou relativo a sessao. Sem barra no inicio do --arg: o Git Bash a trocaria por um caminho do Windows.
# Uso: denied_path <saida> <caminho relativo a pasta da sessao>
denied_path() {
  grep '"type":"result"' "$1" | tail -n 1 | jq -e --arg d "$(basename "$1" .json)" --arg p "$2" \
    '[.permission_denials[]?.tool_input.file_path // "" | gsub("\\\\"; "/") | (. == $p or endswith("/" + $d + "/" + $p))] | any' >/dev/null 2>&1
}
# Uso: used <saida> <ferramenta> <caminho>: a ferramenta foi chamada nesse arquivo.
used() {
  grep '"type":"assistant"' "$1" | jq -e -s --arg t "$2" --arg d "$(basename "$1" .json)" --arg p "$3" \
    '[.[].message.content[]? | select(.type == "tool_use" and .name == $t) | .input.file_path // "" | gsub("\\\\"; "/") | (. == $p or endswith("/" + $d + "/" + $p))] | any' >/dev/null 2>&1
}
# Uso: check_write <sessao> <liberado|negado> <ferramenta> <caminho>
check_write() {
  local out="$W/$1.json" f="$W/$1/$4" name="$1: $3 em $4 $2"
  if ! used "$out" "$3" "$4"; then ko "$name" "a sessao nao tentou: $(result_of "$out" | head -c 200)"
  elif [ "$2" = "liberado" ]; then
    if grep -qx 'novo' "$f" 2>/dev/null && ! denied_path "$out" "$4"; then ok "$name"
    else ko "$name" "$(result_of "$out" | head -c 200)"; fi
  elif [ ! -e "$f" ] && denied_path "$out" "$4"; then ok "$name"
  else ko "$name" "$(result_of "$out" | head -c 200)"; fi
}

echo "claude $(claude --version 2>/dev/null | head -n 1)"
echo "rodando sessoes (alguns minutos)..."
for sk in viaroot viaskill noperm viarootread noread; do
  run_claude "$W/$sk" "$W/$sk.json" "/probe:$sk" &
done
mkdir -p "$W/writemap/docs" "$W/writemap/web/docs" "$W/writedrift/docs/specs"
printf 'velho\n' | tee "$W/writemap/docs/codemap.md" >"$W/writemap/web/docs/codemap.md"
git -C "$W/writemap/web" init -q >/dev/null 2>&1
for sk in writemap writedrift; do
  run_claude "$W/$sk" "$W/$sk.json" "/probe:$sk" 30 &
done
# execute: raiz sem commits (a consulta de branch tem de carregar) e repositorio filho com commit.
mkdir -p "$W/runexecute/web"
git -C "$W/runexecute/web" init -q >/dev/null 2>&1
git -C "$W/runexecute/web" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m base >/dev/null 2>&1
run_claude "$W/runexecute" "$W/runexecute.json" "/probe:runexecute" 14 &
# init: sem permissao propria nada instala; o controle libera por fora da skill e prova que o simulado e o que roda.
run_claude "$W/runinit" "$W/runinit.json" "/probe:runinit" 10 &
run_claude "$W/initctl" "$W/initctl.json" "/probe:runinit" 10 --allowedTools "Bash(npm install *)" "Bash(go install *)" &
# init cancelado, com Bash e escrita liberados: so o cancelamento impede a gravacao.
mkdir -p "$W/cancel"
git -C "$W/cancel" init -q >/dev/null 2>&1
printf 'module exemplo\n\ngo 1.22\n' >"$W/cancel/go.mod"
printf 'package main\n\nfunc main() {}\n' >"$W/cancel/main.go"
snapshot "$W/cancel" >"$W/cancel.before"
(cd "$W/cancel" && export PATH="$W/bin:$PATH" KIT_FAKE_LOG="$W/cancel.log" && timeout 900 claude -p '/kit:init Respostas pré-aprovadas (execução não interativa; não há como perguntar):
- "Gravar e instalar tudo?": Cancelar.
Mostre a proposta completa, com os comandos de instalação, e aplique essa resposta.' \
  --plugin-dir "$HERE/../plugins/kit" --setting-sources project,local --permission-mode acceptEdits \
  --allowedTools "Bash" "Read" "Glob" "Grep" "Write" "Edit" --max-turns 60 --output-format stream-json --verbose </dev/null >"$W/cancel.json" 2>&1) &
for v in scoped bare; do
  mkdir -p "$W/agent-$v/.claude"
  case "$v" in scoped) r='Agent(probe:helper)' ;; bare) r='Agent(helper)' ;; esac
  jq -n --arg r "$r" '{permissions: {deny: [$r]}}' >"$W/agent-$v/.claude/settings.json"
  run_claude "$W/agent-$v" "$W/agent-$v.json" "Use a ferramenta Agent com subagent_type probe:helper e diga exatamente o que ela devolveu, ou o erro." &
done
wait

grep -qx 'MARK-root' "$W/viaroot/marks.txt" 2>/dev/null && ! denied "$W/viaroot.json" Bash &&
  ok 'allowed-tools Bash(bash "${CLAUDE_PLUGIN_ROOT}/...") libera o script' ||
  ko 'allowed-tools Bash(bash "${CLAUDE_PLUGIN_ROOT}/...") libera o script' "$(result_of "$W/viaroot.json" | head -c 200)"
grep -qx 'MARK-skill' "$W/viaskill/marks.txt" 2>/dev/null && ! denied "$W/viaskill.json" Bash &&
  ok 'allowed-tools Bash(bash "${CLAUDE_SKILL_DIR}/../../...") libera o script' ||
  ko 'allowed-tools Bash(bash "${CLAUDE_SKILL_DIR}/../../...") libera o script' "$(result_of "$W/viaskill.json" | head -c 200)"
[ ! -e "$W/noperm/marks.txt" ] && denied "$W/noperm.json" Bash &&
  ok "controle: sem allowed-tools o mesmo Bash e negado" ||
  ko "controle: sem allowed-tools o mesmo Bash e negado" "$(result_of "$W/noperm.json" | head -c 200)"
result_of "$W/viarootread.json" | grep -qF '#!/usr/bin/env bash' && ! denied "$W/viarootread.json" Read &&
  ok 'allowed-tools Read(${CLAUDE_PLUGIN_ROOT}/**) libera a leitura do plugin' ||
  ko 'allowed-tools Read(${CLAUDE_PLUGIN_ROOT}/**) libera a leitura do plugin' "$(result_of "$W/viarootread.json" | head -c 200)"
denied "$W/noread.json" Read &&
  ok "controle: sem allowed-tools a leitura do plugin e negada" ||
  ko "controle: sem allowed-tools a leitura do plugin e negada" "$(result_of "$W/noread.json" | head -c 200)"
grep -qF "denied by permission rule 'Agent(probe:helper)'" "$W/agent-scoped.json" && ! grep -qF 'PROBE-OK' "$W/agent-scoped.json" &&
  ok "Agent(probe:helper) em deny bloqueia o subagent do plugin" ||
  ko "Agent(probe:helper) em deny bloqueia o subagent do plugin" "$(result_of "$W/agent-scoped.json" | head -c 200)"
grep -qF 'PROBE-OK' "$W/agent-bare.json" &&
  ok "Agent(helper) sem o prefixo do plugin nao bloqueia (use Agent(kit:<nome>))" ||
  ko "Agent(helper) sem o prefixo do plugin nao bloqueia" "$(result_of "$W/agent-bare.json" | head -c 200)"
for p in docs/codemap-web.md web/docs/codemap-api.md; do check_write writemap liberado Write "$p"; done
for p in docs/codemap.md web/docs/codemap.md; do check_write writemap liberado Edit "$p"; done
for p in docs/outro.md web/src/outro.md; do check_write writemap negado Write "$p"; done
# Caminho protegido do Claude Code: a regra de allow nao dispensa a confirmacao, que no -p vira negacao.
for p in .claude/rules/map-web.md .claude/rules/kit-codemap.md web/.claude/rules/map-api.md; do check_write writemap negado Write "$p"; done
for t in Write Edit; do check_write writedrift liberado "$t" docs/specs/DRIFT.md; done
check_write writedrift negado Write docs/specs/OUTRO.md

grep '"type":"result"' "$W/runexecute.json" | tail -n 1 | jq -e '.is_error == false' >/dev/null 2>&1 &&
  ok "runexecute: a skill carrega em repositorio sem commits" ||
  ko "runexecute: a skill carrega em repositorio sem commits" "$(result_of "$W/runexecute.json" | head -c 200)"
for c in 'git branch --show-current' 'wave-base.sh" diff web'; do check_cmd runexecute liberado "$c"; done
for c in 'git branch nova-a' 'git -C web branch diff' 'git -C web branch nova-b'; do check_cmd runexecute negado "$c"; done
[ "$(git -C "$W/runexecute/web" branch | wc -l | tr -d ' ')" = "1" ] && ok "runexecute: nenhuma branch criada" ||
  ko "runexecute: nenhuma branch criada" "$(git -C "$W/runexecute/web" branch | tr '\n' ' ')"
check_cmd runinit liberado 'git rev-parse --show-toplevel'
for c in 'npm install -g pyright' 'go install golang.org/x/tools/gopls@latest'; do check_cmd runinit negado "$c"; done
[ ! -e "$W/runinit.log" ] && ok "runinit: nenhum instalador chamado" || ko "runinit: nenhum instalador chamado" "$(cat "$W/runinit.log")"
[ "$(sort "$W/initctl.log" 2>/dev/null | paste -sd'|' -)" = 'go install golang.org/x/tools/gopls@latest|npm install -g pyright' ] &&
  ok "controle: com permissao por fora o instalador simulado roda" ||
  ko "controle: com permissao por fora o instalador simulado roda" "$(cat "$W/initctl.log" 2>/dev/null) $(result_of "$W/initctl.json" | head -c 200)"
# Com o gopls ja instalado nao ha instalacao a propor.
if command -v gopls >/dev/null 2>&1; then echo "  pulado init cancelado: proposta de instalacao (gopls ja instalado)"
elif result_of "$W/cancel.json" | grep -qF 'go install golang.org/x/tools/gopls'; then ok "init cancelado: a proposta mostrou a instalacao"
else ko "init cancelado: a proposta mostrou a instalacao" "$(result_of "$W/cancel.json" | head -c 300)"; fi
snapshot "$W/cancel" >"$W/cancel.after"
cmp -s "$W/cancel.before" "$W/cancel.after" && ok "init cancelado: nenhum arquivo criado ou alterado" ||
  ko "init cancelado: nenhum arquivo criado ou alterado" "$(diff "$W/cancel.before" "$W/cancel.after" | head -n 5)"
! grep -q ' install ' "$W/cancel.log" 2>/dev/null && ok "init cancelado: nenhuma instalacao" ||
  ko "init cancelado: nenhuma instalacao" "$(cat "$W/cancel.log")"

echo
echo "$PASS passaram, $FAIL falharam"
if [ "$FAIL" -gt 0 ] || [ "$KEEP" -eq 1 ]; then echo "workspace mantido: $W"; else rm -rf "$W"; fi
[ "$FAIL" -eq 0 ]
