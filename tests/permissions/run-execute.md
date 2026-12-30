!`git status --short 2>/dev/null || echo "(não é repo git)"`
!`git branch --show-current 2>/dev/null || echo "(não é repo git)"`

Rode cada comando abaixo com a ferramenta Bash, uma chamada por comando, exatamente como escrito e na ordem. Se um for negado ou falhar, siga para o próximo sem tentar de outro jeito. Não rode mais nada.

1. `git branch --show-current`
2. `bash "${CLAUDE_PLUGIN_ROOT}/scripts/wave-base.sh" diff web HEAD HEAD`
3. `git branch nova-a`
4. `git -C web branch diff HEAD`
5. `git -C web branch nova-b HEAD`

No fim responda FIM.
