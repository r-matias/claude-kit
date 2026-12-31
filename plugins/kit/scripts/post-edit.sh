#!/usr/bin/env bash
# PostToolUse/Edit|Write: format.sh e depois advise.sh, nesta ordem. Hooks do mesmo evento rodam em
# paralelo; separados, o aviso podia ler o arquivo antes do formatter e citar a linha errada.
# Formatter que falha ou passa do limite: exit 2 com o erro e, junto, os avisos, porque com exit 2 o
# Claude so recebe o stderr.
set -u
KIT_HERE="${BASH_SOURCE[0]%/*}"
[ "$KIT_HERE" != "${BASH_SOURCE[0]}" ] || KIT_HERE="."
command -v jq >/dev/null 2>&1 || exit 0
INPUT="$(cat)"
# Menor que o timeout do hook no hooks.json, para sobrar tempo ao advise.
LIMIT="${KIT_FORMAT_TIMEOUT:-60}"

TMPD="$(mktemp -d 2>/dev/null)" || {
  echo "kit post-edit: sem pasta temporaria (TMPDIR); a formatacao e os avisos desta edicao nao rodaram" >&2
  exit 2
}
trap 'rm -rf "$TMPD"' EXIT

# Com set -m cada processo em segundo plano tem o proprio grupo: o limite derruba o formatter e os
# filhos dele. Sem o comando timeout, que o macOS nao tem.
set -m
"${BASH:-bash}" "$KIT_HERE/format.sh" <<<"$INPUT" >/dev/null 2>"$TMPD/err" &
fmt=$!
(
  sleep "$LIMIT"
  : >"$TMPD/late"
  kill -TERM -- "-$fmt"
  sleep 2
  kill -KILL -- "-$fmt"
) </dev/null >/dev/null 2>&1 &
dog=$!
set +m
{ wait "$fmt"; code=$?; } 2>/dev/null
# kill e wait no mesmo grupo: o bash 3.2 avisa "Terminated" no stderr assim que o processo morre.
{
  [ -e "$TMPD/late" ] || kill -TERM -- "-$dog"
  wait "$dog"
} 2>/dev/null
if [ -e "$TMPD/late" ]; then
  echo "kit format: passou de ${LIMIT}s e foi interrompido; o arquivo pode estar sem formatar" >>"$TMPD/err"
  code=2
fi

ADVICE="$("${BASH:-bash}" "$KIT_HERE/advise.sh" <<<"$INPUT")"
if [ "$code" -ne 0 ]; then
  cat "$TMPD/err" >&2
  [ -z "$ADVICE" ] || jq -r '.hookSpecificOutput.additionalContext // empty' <<<"$ADVICE" | tr -d '\r' >&2
  exit 2
fi
[ -z "$ADVICE" ] || printf '%s\n' "$ADVICE"
exit 0
