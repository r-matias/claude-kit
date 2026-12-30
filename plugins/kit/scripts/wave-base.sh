#!/usr/bin/env bash
# Grava o estado atual da pasta (rastreados e nao rastreados, respeitando .gitignore) como uma
# arvore git e imprime o hash, sem tocar no index nem criar commit. O /kit:execute usa o hash
# como base da wave: `git diff <base> <hash de agora>` e o diff da wave.
# O modo diff mostra o diff entre duas bases em qualquer repositorio. Existe para o /kit:execute nao
# pre-aprovar `git -C * diff *`: o curinga casa qualquer texto e liberaria `git -C . branch nova diff`.
# Uso: wave-base.sh [pasta]
#      wave-base.sh diff <pasta> <base|HEAD> <agora> [--name-only]
set -u

if [ "${1:-}" = "diff" ] && [ "$#" -gt 1 ]; then
  uso="uso: wave-base.sh diff <pasta> <base|HEAD> <agora> [--name-only]"
  [ "$#" -eq 4 ] || { [ "$#" -eq 5 ] && [ "$5" = "--name-only" ]; } || { echo "$uso" >&2; exit 1; }
  for h in "$3" "$4"; do
    [ "$h" = "HEAD" ] && continue
    case "$h" in *[!0-9a-f]* | "") echo "kit: '$h' nao e hash nem HEAD; $uso" >&2; exit 1 ;; esac
  done
  if [ "$#" -eq 5 ]; then exec git -C "$2" diff --name-only "$3" "$4" --; fi
  exec git -C "$2" diff "$3" "$4" --
fi

dir="${1:-.}"
top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null | tr -d '\r')" || true
[ -n "$top" ] || { echo "kit: $dir não está num repositório git" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
real_index="$(git -C "$top" rev-parse --path-format=absolute --git-path index 2>/dev/null | tr -d '\r')"
[ -f "$real_index" ] && cp "$real_index" "$tmp/index"

GIT_INDEX_FILE="$tmp/index" git -C "$top" add -A >/dev/null 2>&1 || { echo "kit: falha ao ler a pasta" >&2; exit 1; }
GIT_INDEX_FILE="$tmp/index" git -C "$top" write-tree | tr -d '\r'
