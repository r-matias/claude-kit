#!/usr/bin/env bash
# Contratos dos scripts do kit, carregado pelo run-tests.sh. Cada caso monta um projeto, chama os
# scripts como o Claude Code chama e compara a transcricao inteira (entrada, exit, stdout, stderr e
# arquivos criados, alterados ou apagados) com tests/contracts/<caso>.txt.
# Casos "conhecida-<item>-*" registram um defeito aceito ate o item do plano que o corrige: a
# transcricao mostra o comportamento de hoje, nao o desejado.
# KIT_CONTRACTS_WRITE=1 regrava as transcricoes em vez de comparar; confira o diff antes de aceitar.
# Compativel com bash 3.2. Descricao dos contratos: docs/contratos.md.

CT_DIR="$HERE/contracts"
CT_OLD="1577836800 +0000"

ct_wanted() {
  [ -z "$FILTER" ] || [[ "contrato: $1" == *"$FILTER"* ]] || [[ "contratos" == *"$FILTER"* ]]
}

ct_commit() { git_q -C "$1" add -A; git_q -C "$1" commit --allow-empty -m "$2"; }
ct_commit_old() { git_q -C "$1" add -A; GIT_AUTHOR_DATE="$CT_OLD" GIT_COMMITTER_DATE="$CT_OLD" git_q -C "$1" commit --allow-empty -m "$2"; }

# Caminho sem symlink (/var do macOS) nem nome curto 8.3 (RUNNER~1 no Windows): com eles os scripts
# mostram e guardam o caminho de outra forma, e a transcricao dependeria da maquina.
ct_canonical() {
  local p
  if [ "$TEST_PLATFORM" = windows ]; then
    p="$(cygpath -l -m "$1")"
    printf '/%s%s' "$(printf '%s' "${p%%:*}" | tr 'A-Z' 'a-z')" "${p#*:}"
  else
    (cd "$1" && pwd -P)
  fi
}

# Pasta do caso em W: proj (projeto), tmp (TMPDIR dos scripts) e bin (claude falso). Zera a transcricao.
ct_begin() {
  CT_NAME="$1"
  W="$(mktemp -d "$TMP_ALL/ct.XXXXXX")"
  W="$(ct_canonical "$W")"
  P="$W/proj"
  mkdir -p "$P" "$W/tmp"
  CT_PATH="$(case_path "$W" "")"
  CT_CWD="proj"
  CT_LOG="$W/transcricao"
  printf '# %s\n' "$2" >"$CT_LOG"
}

# Repositorio com kit.json e um commit de 2020. Uso: ct_repo <pasta> <kit.json>
ct_repo() {
  mkdir -p "$1/.claude" "$1/src"
  printf '%s\n' "$2" >"$1/.claude/kit.json"
  printf 'um\n' >"$1/src/app.ts"
  printf 'rodou.log\n.claude/state/\n' >"$1/.gitignore"
  git_q init "$1"
  ct_commit_old "$1" init
}

ct_note() { printf '\n## %s\n' "$1" >>"$CT_LOG"; }

# "crc tamanho caminho" de cada arquivo do projeto e do TMPDIR; do .git, so as marcas do kit.
ct_disk() {
  (cd "$W" && find proj tmp \( -path '*/.git/*' ! -path '*/.git/kit-*' \) -prune -o -type f -exec cksum {} + | LC_ALL=C sort -k3)
}

ct_body() {
  if [ -s "$1" ]; then awk '{ print "  " $0 }' "$1"; else printf '  (vazio)\n'; fi
}

# Roda um script com a entrada pronta e anota exit, saidas e efeitos em disco.
# Uso: ct_exec <script> <entrada> [argumento...]
ct_exec() {
  local script="$1" input="$2" code
  shift 2
  ct_disk >"$W/antes"
  (cd "$W/$CT_CWD" && PATH="$CT_PATH" TMPDIR="$W/tmp" KIT_NOTIFY_DRY_RUN=1 KIT_NOTIFY_PLATFORM=linux \
    env -u CLAUDE_PROJECT_DIR -u KIT_NTFY_TOPIC -u KIT_DISCORD_WEBHOOK "$TBASH" "$SCRIPTS/$script" "$@" \
    <<<"$input" >"$W/out" 2>"$W/err")
  code=$?
  ct_disk >"$W/depois"
  {
    printf '$ %s%s\n' "$script" "${1:+ $*}"
    [ -z "$input" ] || printf 'entrada: %s\n' "$input"
    printf 'exit: %s\nstdout:\n' "$code"
    ct_body "$W/out"
    printf 'stderr:\n'
    ct_body "$W/err"
    printf 'disco:\n'
    awk '{ v = $1 " " $2; f = $0; sub(/^[0-9]+ [0-9]+ /, "", f) }
      NR == FNR { a[f] = v; next }
      { s[f] = 1; if (!(f in a)) print "criado " f; else if (a[f] != v) print "alterado " f }
      END { for (f in a) if (!(f in s)) print "apagado " f }' "$W/antes" "$W/depois" | LC_ALL=C sort -k2 >"$W/delta"
    [ -s "$W/delta" ] || printf '  (nada)\n'
    while IFS= read -r l; do
      printf '  %s\n' "$l"
      [ "${l%% *}" = "apagado" ] || ct_body "$W/${l#* }" | sed 's/^/  /'
    done <"$W/delta"
  } >>"$CT_LOG"
}

# Hook com a entrada montada por um objeto jq: $d e o cwd e p("x") o caminho de proj/x, os dois no
# formato nativo da plataforma. Uso: ct_hook <script> <objeto jq> [argumento...]
ct_hook() {
  local script="$1" obj="$2" input win=false
  shift 2
  [ "$TEST_PLATFORM" != windows ] || win=true
  input="$(jq -cn --arg w "$(native_path "$W")" --arg c "$CT_CWD" --argjson win "$win" '
    def nat: if $win then gsub("/"; "\\") else . end;
    def p($x): $w + ("/proj/" + $x | nat);
    ($w + ("/" + $c | nat)) as $d | '"$obj" | tr -d '\r')"
  ct_exec "$script" "$input" "$@"
}

ct_bash() { ct_hook guard-bash.sh '{hook_event_name: "PreToolUse", session_id: "A", tool_name: "Bash", tool_input: {command: "'"$1"'"}, cwd: $d'"${2:-}"'}'; }
ct_pwsh() { ct_hook guard-pwsh.sh '{hook_event_name: "PreToolUse", session_id: "A", tool_name: "PowerShell", tool_input: {command: "'"$1"'"}, cwd: $d'"${2:-}"'}'; }
ct_file() { ct_hook guard-files.sh '{hook_event_name: "PreToolUse", session_id: "A", tool_name: "'"$1"'", tool_input: {'"${3:-file_path}"': p("'"$2"'")}, cwd: $d}'; }
ct_edit() { ct_hook post-edit.sh '{hook_event_name: "PostToolUse", session_id: "A", tool_name: "Edit", tool_input: {file_path: p("'"$1"'")}, cwd: $d}'; }
ct_prompt() { ct_hook session-context.sh '{hook_event_name: "UserPromptSubmit", session_id: "'"$1"'", cwd: $d}' --plan-only; }
ct_stop() { ct_hook verify-gate.sh '{hook_event_name: "Stop", session_id: "'"$1"'", stop_hook_active: '"${2:-false}"', cwd: $d'"${3:-}"'}'; }
ct_start() { ct_hook session-context.sh '{hook_event_name: "SessionStart", session_id: "'"$1"'", source: "'"$2"'", cwd: $d}'; }
ct_compact() { ct_hook pre-compact.sh '{hook_event_name: "PreCompact", session_id: "'"$1"'", trigger: "'"$2"'", cwd: $d}'; }

# Tira da transcricao o que muda entre maquinas e execucoes: pasta temporaria (em cada forma que
# aparece), hashes de commit na ordem em que surgem, datas e duracoes.
ct_normalize() {
  local n1 n2 n3 n4 n5
  n1="$(cd "$W" && pwd -P)"
  n2="$(native_path "$W")"
  n3=""
  n4=""
  git_q init "$W/sonda"
  n5="$(git -C "$W/sonda" rev-parse --show-toplevel 2>/dev/null | tr -d '\r')"
  n5="${n5%/sonda}"
  if [ "$TEST_PLATFORM" = windows ]; then
    n3="$(cygpath -m "$W")"
    n4="$(cygpath -u "$n5")"
  fi
  tr -d '\r' <"$CT_LOG" | N1="$n1" N2="$n2" N3="$n3" N4="$n4" N5="$n5" N6="$W" awk '
    # Troca o prefixo <f> por <W>; em forma com barra invertida, o resto do caminho passa a usar /.
    function troca(s, f, back,   o, i, c) {
      if (f == "") return s
      o = ""
      while ((i = index(s, f)) > 0) {
        o = o substr(s, 1, i - 1) "<W>"
        s = substr(s, i + length(f))
        if (!back) continue
        while (s != "") {
          c = substr(s, 1, 1)
          if (c == "\\" && substr(s, 2, 1) != "\"") { o = o "/"; s = substr(s, substr(s, 2, 1) == "\\" ? 3 : 2) }
          else if (c ~ /[A-Za-z0-9_.-]/) { o = o c; s = substr(s, 2) }
          else break
        }
      }
      return o s
    }
    function hashes(s,   o, h) {
      o = ""
      while (match(s, /[0-9a-f]+/)) {
        h = substr(s, RSTART, RLENGTH)
        o = o substr(s, 1, RSTART - 1)
        s = substr(s, RSTART + RLENGTH)
        if (length(h) == 40) { if (!(h in H)) H[h] = "<hash" (++nh) ">"; h = H[h] }
        else if (length(h) == 12 && o ~ /kit-verify-$/) h = "<raiz>"
        o = o h
      }
      return o s
    }
    BEGIN {
      esc = ENVIRON["N2"]; gsub(/\\/, "\\\\", esc)
      bs = (index(ENVIRON["N2"], "\\") > 0)
      D = "[0-9][0-9]"
    }
    {
      if (bs) { $0 = troca($0, esc, 1); $0 = troca($0, ENVIRON["N2"], 1) }
      $0 = troca($0, ENVIRON["N1"], 0); $0 = troca($0, ENVIRON["N5"], 0); $0 = troca($0, ENVIRON["N3"], 0)
      $0 = troca($0, ENVIRON["N4"], 0); $0 = troca($0, ENVIRON["N6"], 0); $0 = troca($0, ENVIRON["N2"], 0)
      gsub(D D "-" D "-" D " " D ":" D, "<data hora>")
      gsub(D D "-" D "-" D, "<data>")
      sub(/ em [0-9][0-9hms]*\047$/, " em <tempo>\047")
      print hashes($0)
    }'
}

ct_end() {
  local want="$CT_DIR/$CT_NAME.txt" label="contrato: $CT_NAME"
  ct_normalize >"$W/obtido"
  if [ "${KIT_CONTRACTS_WRITE:-}" = "1" ]; then
    mkdir -p "$CT_DIR"
    cp "$W/obtido" "$want"
    ok "$label (gravado)"
    return 0
  fi
  if [ ! -f "$want" ]; then
    ko "$label" "sem transcricao em tests/contracts; grave com KIT_CONTRACTS_WRITE=1 e confira"
  elif tr -d '\r' <"$want" | diff - "$W/obtido" >"$W/diff"; then
    ok "$label"
  else
    ko "$label" "difere da linha de base (< esperado, > obtido):
$(head -n 40 "$W/diff")"
  fi
}

g_contratos_guardas() {
  local cfg='{"protected_paths":["gen/**",{"glob":"db/**","message":"Banco gerado pelo build.","write":"deny"}],"guards":{"deny_write":[{"glob":"vendor/**","message":"Dependencia copiada."}]},"permissions":{"groups":["push","segredos"]}}'
  echo "contratos: guardas"

  if ct_wanted hooks-registrados; then
    ct_begin hooks-registrados "Evento, matcher, script, limite e o que acontece se o hook falhar"
    jq -r '.hooks | to_entries[] | .key as $e | .value[] | (.matcher // "-") as $m | .hooks[]
      | "\($e) | \($m) | \(.command | sub("^bash \"\\$\\{CLAUDE_PLUGIN_ROOT\\}/scripts/"; "") | sub("\""; "")) | timeout \(.timeout // "-") | onFailure \(.onFailure // "-") | async \(.async // false)"' \
      "$REPO/plugins/kit/hooks/hooks.json" | tr -d '\r' >>"$CT_LOG"
    ct_end
  fi

  if ct_wanted guarda-bash; then
    ct_begin guarda-bash "PreToolUse/Bash: sem decisao, deny e ask com exit 0, entrada ilegivel com exit 2"
    ct_repo "$P" "$cfg"
    printf 'A=1\n' >"$P/.env"
    mkdir -p "$P/gen"; printf 'x\n' >"$P/gen/a.ts"
    ct_note "sem decisao: saida vazia"; ct_bash "ls src"
    ct_note "push comum: quem pergunta e a permissao do settings, nao o guarda"; ct_bash "git push origin main"
    ct_note "deny"; ct_bash "rm -rf /"
    ct_note "ask"; ct_bash "git checkout -- src/app.ts"
    ct_note "ask vira deny em bypassPermissions"; ct_bash "git checkout -- src/app.ts" ', permission_mode: "bypassPermissions"'
    ct_note "ask seguido de trecho negado: o deny ganha"; ct_bash "git checkout -- src/app.ts && rm -rf /"
    ct_note "escrita pelo shell em caminho protegido"; ct_bash "echo x > gen/a.ts"
    ct_note "leitura de segredo com o grupo segredos"; ct_bash "cat .env"
    ct_note "sem comando na entrada"; ct_hook guard-bash.sh '{hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {}, cwd: $d}'
    ct_note "entrada truncada"; ct_exec guard-bash.sh '{"tool_name":"Bash"'
    ct_note "entrada vazia"; ct_exec guard-bash.sh ''
    ct_note "kit.json invalido: comando sem escrita passa, escrita e negada"
    printf '{ruim\n' >"$P/.claude/kit.json"
    ct_bash "ls src"; ct_bash "echo x > src/app.ts"
    ct_end
  fi

  if ct_wanted guarda-powershell; then
    ct_begin guarda-powershell "PreToolUse/PowerShell: mesmas respostas do guarda de Bash"
    ct_repo "$P" "$cfg"
    ct_note "sem decisao"; ct_pwsh "Get-ChildItem src"
    ct_note "deny"; ct_pwsh "Remove-Item -Recurse -Force /"
    ct_note "ask do grupo push"; ct_pwsh "git push origin main"
    ct_note "ask do grupo push vira deny em bypassPermissions"; ct_pwsh "git push origin main" ', permission_mode: "bypassPermissions"'
    ct_note "entrada truncada"; ct_exec guard-pwsh.sh '{"tool_name":"PowerShell"'
    ct_end
  fi

  if ct_wanted pasta-temporaria; then
    ct_begin pasta-temporaria "scratchpad_dir na entrada: remocao recursiva liberada so dentro da pasta temporaria da sessao"
    ct_repo "$P" "$cfg"
    mkdir -p "$W/tmp/s/1/scratchpad/copia" "$W/tmp/s/2/scratchpad/copia"
    local sc=', scratchpad_dir: "\($w + ("/tmp/s/1/scratchpad" | nat))"'
    ct_note "subpasta: sem decisao"
    ct_bash 'rm -rf \"\($w + ("/tmp/s/1/scratchpad/copia" | nat))\"' "$sc"
    ct_pwsh 'Remove-Item -Recurse -Force \($w + ("/tmp/s/1/scratchpad/copia" | nat))' "$sc"
    ct_note "a propria pasta: deny"
    ct_bash 'rm -rf \"\($w + ("/tmp/s/1/scratchpad" | nat))\"' "$sc"
    ct_pwsh 'Remove-Item -Recurse -Force \($w + ("/tmp/s/1/scratchpad" | nat))' "$sc"
    ct_note "pasta de outra sessao: deny"; ct_bash 'rm -rf \"\($w + ("/tmp/s/2/scratchpad/copia" | nat))\"' "$sc"
    ct_note "entrada sem o campo: deny"; ct_bash 'rm -rf \"\($w + ("/tmp/s/1/scratchpad/copia" | nat))\"'
    ct_note "inicio da sessao: lembrete de limpeza"
    ct_hook session-context.sh '{hook_event_name: "SessionStart", session_id: "A", source: "startup", cwd: $d'"$sc"'}'
    ct_end
  fi

  if ct_wanted guarda-arquivos; then
    ct_begin guarda-arquivos "PreToolUse/Edit, Write e NotebookEdit: sem decisao, deny com exit 0, entrada ilegivel com exit 2"
    ct_repo "$P" "$cfg"
    mkdir -p "$P/gen"; printf 'x\n' >"$P/gen/a.ts"
    ct_note "sem decisao"; ct_file Edit src/app.ts
    ct_note "segredo"; ct_file Write .env
    ct_note "exemplo de segredo"; ct_file Write .env.example
    ct_note "protected_paths em texto: editar nega, arquivo novo passa"; ct_file Edit gen/a.ts; ct_file Write gen/novo.ts
    ct_note "protected_paths com message e write deny: nem arquivo novo"; ct_file Write db/novo.sql
    ct_note "guards.deny_write"; ct_file Write vendor/x.js
    ct_note "NotebookEdit usa notebook_path"; ct_file NotebookEdit secrets/n.ipynb notebook_path
    ct_note "sem caminho na entrada"; ct_hook guard-files.sh '{hook_event_name: "PreToolUse", tool_name: "Edit", tool_input: {}, cwd: $d}'
    ct_note "entrada truncada"; ct_exec guard-files.sh '{"tool_name":"Edit"'
    ct_note "tipo errado em protected_paths"
    printf '{"protected_paths":"gen/**"}\n' >"$P/.claude/kit.json"; ct_file Edit src/app.ts
    ct_note "kit.json invalido: so o proprio kit.json pode ser escrito"
    printf '{ruim\n' >"$P/.claude/kit.json"; ct_file Edit src/app.ts; ct_file Edit .claude/kit.json
    ct_end
  fi

  if ct_wanted pos-edicao; then
    ct_begin pos-edicao "PostToolUse: formatter e avisos; aviso em JSON com exit 0, falha em texto com exit 2"
    ct_repo "$P" '{"format":{"src/ruim*":"echo erro de formato; exit 3","src/*.ts":"printf \"formatado\\n\" >>{files}"},"coupled_changes":[{"when":["src/**"],"require":["docs/**"],"message":"Codigo pede manual.","hint":"docs/manual.md","level":"warn"}],"diff_deny":[{"pattern":"TODO","files":["src/**"],"message":"Pendencia nova.","level":"warn"}]}'
    printf 'um\nTODO dois\n' >"$P/src/app.ts"
    ct_note "formata e avisa"; ct_edit src/app.ts
    ct_note "aviso repetido na mesma sessao nao sai"; ct_edit src/app.ts
    printf 'x\n' >"$P/src/ruim.ts"
    ct_note "formatter que falha: exit 2, erro e aviso no stderr"; ct_edit src/ruim.ts
    ct_note "arquivo sem formatter nem regra"; ct_edit .gitignore
    ct_end
  fi
}

g_contratos_gate() {
  local cfg
  echo "contratos: gate"

  if ct_wanted gate-comandos; then
    ct_begin gate-comandos "Stop: comandos com {files}, bloqueio com exit 2 e continuacao com systemMessage"
    ct_repo "$P" '{"commands":{"lista":"for f in {files}; do echo \"[$f]\"; done >>rodou.log","sql":{"run":"echo sql {files} >>rodou.log","files":["db/**"]},"teste":"test ! -e src/quebra.ts || { echo teste falhou; exit 1; }"},"verify_on_stop":["lista","sql","teste"],"source_globs":["src/**"]}'
    printf 'velho\n' >"$P/src/apagado.ts"; ct_commit_old "$P" apagado
    ct_note "nada alterado: nenhum comando roda"; ct_stop A
    rm -f "$P/src/apagado.ts"
    printf 'dois\n' >>"$P/src/app.ts"; printf 'x\n' >"$P/src/com espaco.ts"; printf 'x\n' >"$P/src/d'agua & cia.ts"; printf 'x\n' >"$P/leia.txt"
    ct_note "verde: {files} recebe os alterados que existem, citados; sql nao tem arquivo e nao roda"; ct_stop A
    ct_note "mesmo estado: o cache evita rodar de novo"; ct_stop A
    printf 'x\n' >"$P/src/quebra.ts"
    ct_note "vermelho: exit 2 com a mensagem no stderr"; ct_stop A
    ct_note "passada seguinte ao bloqueio, ainda vermelha: exit 0, systemMessage no stdout"; ct_stop A true
    rm -f "$P/src/quebra.ts"
    ct_note "passada seguinte ao bloqueio, corrigida: exit 0 sem saida"; ct_stop A true
    ct_note "kit.json invalido bloqueia"; printf '{ruim\n' >"$P/.claude/kit.json"; ct_stop A
    ct_end
  fi

  if ct_wanted gate-dominio; then
    ct_begin gate-dominio "Stop: key_parity, coupled_changes e diff_deny na mesma mensagem; o que o kit-skip libera"
    ct_repo "$P" '{"commands":{"teste":"test ! -e src/quebra.ts || { echo teste falhou; exit 1; }"},"verify_on_stop":["teste"],"source_globs":["src/**"],"key_parity":[{"files":["i18n/pt.json","i18n/en.json"],"message":"Traducao faltando."}],"coupled_changes":[{"when":["src/**"],"require":["docs/**"],"message":"Codigo pede manual.","hint":"docs/manual.md"}],"diff_deny":[{"pattern":"TODO","files":["src/**"],"message":"Pendencia nova."}]}'
    mkdir -p "$P/i18n"; printf '{"a":"1"}\n' >"$P/i18n/pt.json"; printf '{"a":"1"}\n' >"$P/i18n/en.json"; ct_commit_old "$P" i18n
    printf 'TODO dois\n' >>"$P/src/app.ts"; printf 'x\n' >"$P/src/quebra.ts"; printf '{"a":"1","b":"2"}\n' >"$P/i18n/pt.json"
    ct_note "todas as falhas numa mensagem"; ct_stop A
    printf 'Regra nao se aplica: renomeacao.\n' >"$P/.claude/kit-skip"
    ct_note "kit-skip libera so coupled_changes e diff_deny, e fica guardado enquanto o resto falha"; ct_stop A
    rm -f "$P/src/quebra.ts"; printf '{"a":"1"}\n' >"$P/i18n/pt.json"
    ct_note "sem outra falha: kit-skip consumido e registrado no log"; ct_stop A
    printf '\n' >"$P/.claude/kit-skip"
    ct_note "kit-skip vazio nao libera"; ct_stop A
    printf 'um\ntres\n' >"$P/src/app.ts"; mkdir -p "$P/docs"; printf 'x\n' >"$P/docs/manual.md"
    printf 'Justificativa sem uso.\n' >"$P/.claude/kit-skip"
    ct_note "nenhuma regra violada: o kit-skip e consumido mesmo assim"; ct_stop A
    ct_end
  fi

  if ct_wanted gate-adiado; then
    ct_begin gate-adiado "Stop com subagent em execucao: adia, preserva o inicio do turno e verifica depois"
    ct_repo "$P" '{"commands":{"teste":"echo teste falhou; false"},"verify_on_stop":["teste"],"source_globs":["src/**"],"notify":{"done":true,"done_min_seconds":0}}'
    ct_note "inicio do turno"; ct_prompt A
    printf 'dois\n' >>"$P/src/app.ts"; ct_commit "$P" turno
    ct_note "subagent rodando: exit 0 calado, sem notificacao"; ct_stop A false ', background_tasks: [{type: "subagent", status: "running"}]'
    ct_note "mensagem do subagent nao regrava o inicio do turno"; ct_prompt A
    ct_note "sem subagent: o commit do turno e cobrado"; ct_stop A
    ct_end
  fi

  if ct_wanted gate-notificacao; then
    ct_begin gate-notificacao "Stop liberado notifica e consome o turn-start; bloqueado, nao"
    ct_repo "$P" '{"commands":{"teste":"test ! -e src/quebra.ts"},"verify_on_stop":["teste"],"source_globs":["src/**"],"notify":{"done":true,"waiting":true,"done_min_seconds":0}}'
    ct_prompt A
    printf 'x\n' >"$P/src/quebra.ts"
    ct_note "bloqueado"; ct_stop A
    rm -f "$P/src/quebra.ts"
    ct_note "liberado"; ct_stop A true
    ct_note "Notification com notify.waiting"
    ct_hook notify.sh '{hook_event_name: "Notification", session_id: "A", message: "precisa de permissao", notification_type: "permission_prompt", cwd: $d}'
    ct_note "Notification sem notify no kit.json"; printf '{}\n' >"$P/.claude/kit.json"
    ct_hook notify.sh '{hook_event_name: "Notification", session_id: "A", message: "precisa de permissao", notification_type: "permission_prompt", cwd: $d}'
    ct_end
  fi

  # Comandos recebem tudo o que mudou no turno; as regras de dominio, so o que nao veio de fora.
  cfg='{"commands":{"lista":"echo {files} >>rodou.log"},"verify_on_stop":["lista"],"source_globs":["db/**"],"coupled_changes":[{"when":["db/**"],"require":["docs/**"],"message":"Banco pede manual."}]}'
  if ct_wanted gate-merge; then
    ct_begin gate-merge "Stop depois de merge: separa o que veio do outro lado; sem separar, cobra tudo e diz o motivo"
    ct_repo "$P" "$cfg"
    git_q -C "$P" checkout -b lado; mkdir -p "$P/db"; printf 'x\n' >"$P/db/lado.sql"; ct_commit_old "$P" lado
    git_q -C "$P" checkout main; printf 'x\n' >"$P/main.txt"; ct_commit_old "$P" main
    ct_note "inicio do turno"; ct_prompt A
    git_q -C "$P" merge --no-ff --no-commit lado
    ct_note "merge aberto: a regra nao cobra, o comando recebe o arquivo"; ct_stop A
    git_q -C "$P" commit --no-edit
    ct_note "merge commitado"; ct_stop A
    printf 'y\n' >"$P/db/meu.sql"
    ct_note "arquivo proprio do turno: a regra cobra so ele"; ct_stop A
    rm -f "$P/db/meu.sql"
    git_q -C "$P" checkout -b novo; printf 'z\n' >"$P/db/novo.sql"; ct_commit "$P" novo
    git_q -C "$P" checkout main; printf 'y\n' >"$P/main.txt"; ct_commit "$P" main2; git_q -C "$P" merge --no-ff novo
    ct_note "outro lado com commit deste turno: nao separa"; ct_stop A
    ct_end
  fi

  if ct_wanted gate-fast-forward; then
    ct_begin gate-fast-forward "Stop depois de fast-forward: separa os commits de fora; sem reflog, cobra tudo e diz o motivo"
    ct_repo "$P" "$cfg"
    git_q -C "$P" checkout -b fora; mkdir -p "$P/db"; printf 'x\n' >"$P/db/fora.sql"; ct_commit_old "$P" fora
    git_q -C "$P" checkout main
    ct_note "inicio do turno"; ct_prompt A
    git_q -C "$P" merge --ff-only fora
    ct_note "so commits de fora"; ct_stop A
    printf 'y\n' >"$P/db/meu.sql"; ct_commit "$P" meu
    ct_note "commit do turno em cima deles"; ct_stop A
    rm -f "$P/.git/logs/HEAD"
    ct_note "sem reflog do HEAD"; ct_stop A
    ct_end
  fi

  if ct_wanted configuracao-em-cadeia; then
    ct_begin configuracao-em-cadeia "Pasta-mae sem git com repositorios filhos: comandos do kit.json mais proximo, dominio e protecao de todos"
    mkdir -p "$P/.claude"
    printf '%s\n' '{"commands":{"mae":"echo mae; false"},"verify_on_stop":["mae"],"source_globs":["**/*.ts"],"protected_paths":["api/gen/**"],"coupled_changes":[{"when":["api/src/**"],"require":["web/src/**"],"message":"API pede web."}]}' >"$P/.claude/kit.json"
    ct_repo "$P/api" '{"commands":{"api":"echo api {files}; false"},"verify_on_stop":["api"],"source_globs":["src/**"]}'
    ct_repo "$P/web" '{}'
    rm -rf "$P/web/.claude"; ct_commit_old "$P/web" semkit
    mkdir -p "$P/api/gen"; printf 'x\n' >"$P/api/gen/a.ts"; ct_commit_old "$P/api" gen
    ct_note "sessao na pasta-mae"; ct_file Edit api/gen/a.ts
    printf 'dois\n' >>"$P/api/src/app.ts"
    ct_stop A
    CT_CWD=proj/api
    ct_note "sessao no filho: o kit.json da mae nao vale"; ct_file Edit api/gen/a.ts; ct_stop B
    ct_end
  fi
}

g_contratos_sessao() {
  echo "contratos: sessao e apoio"

  if ct_wanted planos-e-contexto; then
    ct_begin planos-e-contexto "SessionStart e UserPromptSubmit: contexto, planos ativos e marcas do inicio do turno"
    ct_repo "$P" '{"inject_plan_on_prompt":true,"plan_dirs":["planos"],"notify":{"done":true}}'
    mkdir -p "$P/docs/specs/ativo" "$P/docs/specs/pronto" "$P/docs/specs/parado" "$P/planos"
    printf '# Ativo\n- [x] 1. Feita\n- [ ] 2. Pendente\n  - [ ] Checkpoint\n' >"$P/docs/specs/ativo/PLAN.md"
    printf '# Pronto\n- [x] 1. Feita\n' >"$P/docs/specs/pronto/PLAN.md"
    printf '# Parado\n- [ ] 1. Pendente\n' >"$P/docs/specs/parado/PLAN.md"
    printf '# Outro\n* [X] 1. Feita\n* [ ] 2. Pendente\n' >"$P/planos/outro.md"
    ct_commit_old "$P" planos
    touch -d "@$(($(date +%s) - 3600))" "$P/docs/specs/ativo/PLAN.md"
    touch -d "@$(($(date +%s) - 7200))" "$P/planos/outro.md"
    touch -d "@$(($(date +%s) - 20 * 86400))" "$P/docs/specs/parado/PLAN.md"
    printf 'dois\n' >>"$P/src/app.ts"
    ct_note "inicio de sessao"; ct_start A startup
    ct_note "inicio de turno"; ct_prompt A
    ct_note "sem session_id: nenhuma marca de HEAD"; ct_hook session-context.sh '{hook_event_name: "UserPromptSubmit", cwd: $d}' --plan-only
    ct_note "antes de compactar"; ct_compact A auto
    ct_note "depois de compactar"; ct_start A compact
    ct_end
  fi

  if ct_wanted base-da-wave; then
    ct_begin base-da-wave "wave-base.sh: hash da arvore sem tocar no index, diff entre bases e uso errado"
    ct_repo "$P" '{}'
    ct_exec wave-base.sh '' .
    b0="$(git -C "$P" rev-parse 'HEAD^{tree}' | tr -d '\r')"
    printf 'dois\n' >>"$P/src/app.ts"; printf 'novo\n' >"$P/src/novo.ts"; printf 'x\n' >"$P/rodou.log"
    ct_note "alterado e nao rastreado entram, ignorado nao"; ct_exec wave-base.sh '' .
    b1="$(sed -n 1p "$W/out" | tr -d '\r')"
    ct_exec wave-base.sh '' diff . "$b0" "$b1"
    ct_exec wave-base.sh '' diff . HEAD "$b1" --name-only
    { printf 'git status --short:\n'; git -C "$P" status --short | sed 's/^/  /'; } >>"$CT_LOG"
    ct_note "uso errado"; ct_exec wave-base.sh '' diff . main HEAD; ct_exec wave-base.sh '' diff .
    CT_CWD=tmp; ct_note "fora de repositorio"; ct_exec wave-base.sh '' .
    ct_end
  fi

  if ct_wanted scripts-de-apoio; then
    ct_begin scripts-de-apoio "Scripts chamados pelas skills: codigos de saida, saida e arquivos gravados"
    ct_repo "$P" '{"source_globs":["src/**"],"guards":{"allow_write":["**"]},"permissions":{"groups":["push","nada"]}}'
    ct_note "uso errado"
    ct_exec setup.sh ''; ct_exec ui.sh ''; ct_exec merge-json.sh ''; ct_exec map-partition.sh '' --nada
    ct_note "setup.sh guards com entrada ignorada"; ct_exec setup.sh '' guards
    ct_note "map-partition.sh"; ct_exec map-partition.sh ''; ct_exec map-partition.sh '' --status
    printf '{"permissions":{"allow":["Bash(ls *)"]},"model":"meu"}\n' >"$P/.claude/settings.json"
    printf '{"permissions":{"allow":["Bash(pwd)"]},"model":"outro"}\n' >"$W/tmp/proposta.json"
    ct_note "merge-json.sh: so acrescenta, com backup"
    ct_exec merge-json.sh '' --apply .claude/settings.json ../tmp/proposta.json
    ct_note "merge-json.sh: segunda vez nao muda nada"; ct_exec merge-json.sh '' --apply .claude/settings.json ../tmp/proposta.json
    ct_note "merge-json.sh: settings.local.json recusado"; ct_exec merge-json.sh '' --apply .claude/settings.local.json ../tmp/proposta.json
    ct_note "merge-json.sh --check acusa perda"; ct_exec merge-json.sh '' --check .claude/settings.json ../tmp/proposta.json
    ct_end
  fi
}

g_contratos_conhecidas() {
  echo "contratos: falhas conhecidas"

  if ct_wanted conhecida-b2-segredos-no-filho; then
    ct_begin conhecida-b2-segredos-no-filho "FALHA CONHECIDA (B2): com o cwd no repositorio filho, o grupo segredos da pasta-mae nao vale"
    mkdir -p "$P/.claude"; printf '{"permissions":{"groups":["segredos"]}}\n' >"$P/.claude/kit.json"
    ct_repo "$P/api" '{}'; printf 'A=1\n' >"$P/api/.env"
    ct_note "cwd na pasta-mae: negado"; ct_bash "cat api/.env"
    CT_CWD=proj/api
    ct_note "cwd no filho: passa"; ct_bash "cat .env"
    ct_end
  fi

  if ct_wanted conhecida-b4-inicio-do-turno; then
    ct_begin conhecida-b4-inicio-do-turno "FALHA CONHECIDA (B4): o prompt de B apaga o inicio do turno de A e o commit de A escapa do gate"
    ct_repo "$P" '{"commands":{"teste":"echo teste falhou; false"},"verify_on_stop":["teste"],"source_globs":["src/**"]}'
    ct_note "turno A comeca e commita"; ct_prompt A
    printf 'dois\n' >>"$P/src/app.ts"; ct_commit "$P" turno
    ct_note "controle, sem B: o commit de A e cobrado"; ct_stop A
    ct_note "turno B comeca"; ct_prompt B
    ct_note "A termina: nada e verificado"; ct_stop A
    ct_note "B termina: o commit nao e dele"; ct_stop B
    ct_end
  fi

  if ct_wanted conhecida-b4-concluido; then
    ct_begin conhecida-b4-concluido "FALHA CONHECIDA (B4): o prompt de B toma o turn-start e A termina sem o aviso de concluido"
    ct_repo "$P" '{"notify":{"done":true,"done_min_seconds":0}}'
    ct_prompt A; ct_prompt B
    ct_note "A termina: sem aviso"; ct_stop A
    ct_note "B termina: com aviso"; ct_stop B
    ct_end
  fi

  if ct_wanted conhecida-b4-snapshot; then
    ct_begin conhecida-b4-snapshot "FALHA CONHECIDA (B4): A retoma da compactacao com o snapshot gravado por B"
    ct_repo "$P" '{}'
    ct_note "A compacta (auto)"; ct_compact A auto
    printf 'dois\n' >>"$P/src/app.ts"
    ct_note "B compacta (manual)"; ct_compact B manual
    ct_note "A recebe o snapshot manual de B"; ct_start A compact
    ct_end
  fi

  if ct_wanted conhecida-b4-kit-skip; then
    ct_begin conhecida-b4-kit-skip "FALHA CONHECIDA (B4): B consome a justificativa escrita no turno de A"
    ct_repo "$P" '{"coupled_changes":[{"when":["src/**"],"require":["docs/**"],"message":"Codigo pede manual."}]}'
    printf 'dois\n' >>"$P/src/app.ts"; printf 'Justificativa do turno A.\n' >"$P/.claude/kit-skip"
    ct_note "B termina primeiro: liberado com a justificativa de A"; ct_stop B
    ct_note "A termina: bloqueado"; ct_stop A
    ct_end
  fi
}
