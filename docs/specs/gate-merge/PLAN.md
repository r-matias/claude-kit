# Plano: Gate de fim de turno com merge
Base do plano: 3cebff6d387b13a43f83bfd522bc246db4214456
Spec: ./SPEC.md

## must_haves
### truths
- T1. Com merge aberto separável, arquivo que veio só do outro lado, ou mesclado dos dois lados sem conflito, sem edição no turno, não dispara `coupled_changes` nem satisfaz `require`: o gate sai com 0, notifica concluído como qualquer turno liberado e a saída não tem `[merge]`.
- T2. Caminho não mesclado no índice (`git ls-files -u`) continua na lista mesmo com conteúdo igual ao do resultado automático: exit 2 citando o arquivo.
- T3. Conflito resolvido à mão ou pelo rerere continua na lista: exit 2 citando o arquivo quando nenhum `require` foi escrito no turno.
- T4. Conflito sem marcador (modificado de um lado, apagado do outro) resolvido deixando o arquivo igual ao resultado automático sai da lista: exit 0.
- T5. Arquivo do merge editado à mão depois, arquivo não rastreado criado durante o merge e arquivo de commit normal do turno feito antes de abrir o merge continuam na lista: exit 2 citando cada um.
- T6. `require` presente só em arquivo que veio do merge não satisfaz a regra cujo `when` foi disparado por arquivo escrito no turno: exit 2.
- T7. Merge aberto antes do turno e ainda aberto recebe o mesmo tratamento: sem edição, exit 0; com edição manual casando `when`, exit 2.
- T8. `verify_on_stop` e `key_parity` continuam com a lista inteira: com merge aberto e arquivo do outro lado casando `source_globs`, o comando roda (exit 2 quando falha), e par de `key_parity` que veio do merge com chave divergente bloqueia.
- T9. Com vários repositórios na sessão e merge aberto em um só, o tratamento vale só nele: exit 2 citando só o arquivo do repositório com a edição normal.
- T10. `diff_deny` com merge aberto separável: linha proibida que veio do outro lado não aparece, nem dentro de arquivo com conflito resolvido; linha escrita na resolução ou em edição manual aparece como `arquivo:linha` do arquivo atual; linha de commit normal do turno anterior ao merge e arquivo não rastreado contam.
- T11. Merge commitado no turno sem conflito e sem edição não acrescenta nada à lista (exit 0); com conflito resolvido casando `when`, exit 2 citando o arquivo.
- T12. Merge commitado com conflito resolvido, seguido de commit normal em outro arquivo: a mensagem cita os dois arquivos e nenhum outro do outro lado.
- T13. `diff_deny` com merge commitado no turno: linha do outro lado não aparece (exit 0); linha escrita na resolução aparece com `arquivo:linha` do arquivo atual (exit 2).
- T14. Fast-forward no turno que traz commit de merge separável: o arquivo que entrou só por esse merge sai (exit 0); commit direto trazido junto continua cobrado.
- T15. Dois merges no intervalo, um separável e um de três pais: exit 2 citando só o arquivo do merge de três pais, com a linha `[merge]` e "merge com mais de dois pais"; o merge não separável não impede separar o outro.
- T16. Com mais de 20 commits de merge no intervalo, nenhum é separado: exit 2 pelo diff único, com a linha `[merge]` e "mais de 20 merges desde o início do turno"; com 20, todos são separados; o merge aberto continua tratado.
- T17. Merge (aberto ou commitado) cujo outro lado tem commit com data do commit igual ou posterior ao início do turno não é separado: exit 2 com `[merge] não foi possível separar o que veio do merge em <repositório>: outro lado com commit feito neste turno`. Vale para commit feito no turno numa branch e para commit antigo refeito com `--amend` (data do autor anterior ao turno, data do commit dentro dele).
- T18. Sem a marca do início do turno desta sessão (gate chamado com outro `session_id`), merge aberto não é separado: exit 2 com a linha `[merge]` e "sem a marca do início do turno".
- T19. Git sem `merge-tree --write-tree`, erro do `git merge-tree` e merge aberto com mais de dois pais: o gate cobra tudo desse merge e a linha `[merge]` traz o motivo.
- T20. A linha `[merge]` sai uma vez por repositório e motivo distinto, e só quando o gate bloqueia: no stderr com exit 2 e no `systemMessage` com `stop_hook_active`. Turno liberado não a mostra, o stderr continua com uma única linha `kit verify-gate:` e a mensagem inteira continua cabendo em 10.000 caracteres.
- T21. Sem merge aberto e sem commit de merge no intervalo, o resultado é idêntico ao de hoje: as fixtures `verify-gate*.json` e os casos atuais do grupo `guardas` passam sem alteração.
- T22. `docs/reference.md` descreve o que conta como alterado e como linha adicionada com merge, a linha `[merge]` e o limite conhecido; `docs/design.md` traz a decisão com a nota dos objetos soltos; `CHANGELOG.md` e `plugin.json` estão em 0.10.13 e `claude plugin validate` passa.

### artifacts
- `plugins/kit/scripts/lib.sh` — instante da marca do início do turno, resultado automático de um merge com o motivo quando não dá, teste de merge separável e linhas adicionadas sem o que veio de merge.
- `plugins/kit/scripts/verify-gate.sh` — segunda lista de alterados (sem o que veio de merge separável) para `run_coupled` e `run_diff_deny`, estado de merge por repositório e linha `[merge]` na mensagem de bloqueio.
- `docs/reference.md` — "Checks de domínio" e a linha do `verify-gate.sh` na tabela de hooks.
- `docs/design.md` — decisão "Merge não é mudança do turno; na dúvida, cobra".
- `CHANGELOG.md` — seção `## 0.10.13`.
- `plugins/kit/.claude-plugin/plugin.json` — versão 0.10.13.

### tests
- `tests/run-tests.sh` (grupo `guardas`, `g_guardas`) — casos roteirizados novos: funções da lib chamadas direto (base de T1, T10, T17, T18, T19) e o gate com repositório de dois lados (T1 a T20), incluindo os 19 casos da Verificação ponta a ponta da SPEC. Os casos atuais do grupo cobrem T21.
- `tests/run-tests.sh` (grupo `estaticas`, `g_estaticas`) — caso novo que confere os docs e a seção da versão no CHANGELOG (T22); `claude plugin validate`, que já roda ali, cobre a versão.
- `tests/fixtures/verify-gate.json`, `verify-gate-domain.json`, `verify-gate-diff-deny.json`, `verify-gate-multirepo.json`, `verify-gate-notify.json` — existentes, sem edição: 85 casos sem merge que têm de sair iguais (T21).

## Interfaces
- `kit_turn_time <repo> <session_id>` — stdout: mtime de `<gitdir>/kit-turn-head` em segundos desde a época, só quando a marca é desta sessão (`kit_turn_mark` não vazio); vazio no resto. Status 0. Tarefa 1; consumida pelo `verify-gate.sh` (tarefa 3).
- `kit_merge_auto_to <repo> <P1> <P2>` — roda `git merge-tree --write-tree --allow-unrelated-histories --no-messages <P1> <P2>` e devolve em `KIT_MERGE_TREE` a árvore (primeira linha da saída, com status 0 ou 1) e em `KIT_MERGE_WHY` o motivo quando a árvore fica vazia: `git sem merge-tree --write-tree (anterior ao 2.38)` com status 129, `erro do git merge-tree` com qualquer outro status maior que 1 ou saída sem árvore. Status 0. Tarefa 1.
- `kit_merge_sep_to <repo> <instante> <P1> <P2>` — teste de merge separável de dois pais, na ordem: `<instante>` vazio → `KIT_MERGE_WHY` = `sem a marca do início do turno`; algum commit de `<P1>..<P2>` com `%ct` igual ou posterior a `<instante>` → `outro lado com commit feito neste turno`; senão o resultado de `kit_merge_auto_to`. Separável é `KIT_MERGE_TREE` não vazio. Status 0. Tarefa 1; consumida nas tarefas 3 e 6.
- `kit_merge_lines <repo> <P1> <árvore> <lista-rastreados>` — stdout `caminho<TAB>linha`: linhas do arquivo atual que o outro lado acrescentou (estão em `git diff <P1> <árvore>`) e que seguem intactas na árvore de trabalho, com o número da linha no arquivo atual. Tarefa 2; uso interno de `kit_added_lines_merge`.
- `kit_added_lines_merge <repo> <base> <lista-rastreados> <lista-nao-rastreados> <lista-merges>` — mesma saída de `kit_added_lines` (`caminho<TAB>linha<TAB>texto`), sem as linhas de `kit_merge_lines` de cada merge de `<lista-merges>` (arquivo com uma linha `P1<TAB>árvore` por merge separável). Arquivo ausente ou vazio: saída idêntica à de `kit_added_lines`. Tarefa 2; consumida por `dd_collect` (tarefa 5).
- `kit_turn_mark <repo> <session_id>`, `kit_turn_base <repo> <session_id>`, `kit_added_lines <repo> <base> <lista-rastreados> <lista-nao-rastreados>` — assinatura e resultado inalterados (consumidos pelo `advise.sh`). O arquivo `<gitdir>/kit-turn-head` continua com `<session_id> <commit>`.
- Arquivos temporários do gate, em `$TMPD`: `own` (segunda lista, caminhos absolutos, mesmo formato de `all`), `orels` (segunda lista relativa à raiz do kit.json, mesmo formato de `rels`), `mg-<k>` (uma linha `P1<TAB>árvore` por merge separável do k-ésimo repositório de `REPOS`, contado de 1 como em `dd_collect`), `merge-notes` (uma linha `repositório<TAB>motivo` por merge não separável). Tarefa 3 cria; tarefas 4 a 7 consomem ou ampliam.
- Linha da mensagem de bloqueio: `[merge] não foi possível separar o que veio do merge em <repositório>: <motivo>`, com `<repositório>` de `repo_name`, depois das falhas numeradas, uma por par repositório e motivo. Motivos, texto exato: `git sem merge-tree --write-tree (anterior ao 2.38)`, `merge com mais de dois pais`, `erro do git merge-tree`, `outro lado com commit feito neste turno`, `sem a marca do início do turno`, `mais de 20 merges desde o início do turno`. Tarefa 4 imprime; tarefas 3, 6 e 7 gravam os motivos.
- Intervalo: `git rev-list --first-parent <início do turno>..HEAD`, só quando o início do turno é ancestral do HEAD; teto de 20 commits de merge por repositório. Tarefas 6 e 7.
- Contrato do hook Stop: inalterado (exit 2 com mensagem única no stderr; `systemMessage` na passada com `stop_hook_active`). Nenhuma chave nova no `kit.json`.
- Helpers de teste em `g_guardas` (tarefa 1 cria; tarefas 3 a 7 consomem):
  - `mg_new <nome> <kit.json>` — cria `G` (repositório em `$TMP_ALL`, branch `main`, commit inicial com datas de 2020 e o `.claude/kit.json` dado) e `MT` (pasta fora do repositório, usada como `TMPDIR` dos hooks).
  - `mg_side <branch> <arquivo> <conteúdo> [<ponto de partida>]` — cria a branch a partir de `main` (ou do ponto dado), grava e commita o arquivo com `GIT_AUTHOR_DATE` e `GIT_COMMITTER_DATE` em `2020-01-01T00:00:00` e volta para `main`.
  - `mg_prompt [<session_id>]` — roda `session-context.sh --plan-only` com `cwd` em `$G` (padrão `mg`).
  - `mg_gate [<session_id>] [<stop_hook_active>]` — roda o `verify-gate.sh` com `TMPDIR="$MT"` e `PATH="${MG_PATH:-$PATH}"`; deixa o exit em `mg_c`, o stderr em `mg_e` e o stdout em `mg_o`.
  - `mg_fakegit <status>` — cria `$MT/bin/git`, que sai com `<status>` quando algum argumento é `merge-tree` e repassa o resto ao git real, e define `MG_PATH="$MT/bin:$PATH"`.

## Wave 1 — Funções de merge na lib
Paralelo: nenhum
Base: 3cebff6d387b13a43f83bfd522bc246db4214456

- [x] 1. Calcular na lib o instante do início do turno, o resultado automático de um merge e se ele é separável
  - files: `plugins/kit/scripts/lib.sh`, `tests/run-tests.sh`
  - behavior:
    - marca desta sessão gravada pelo `session-context.sh --plan-only` → `kit_turn_time` devolve só dígitos, entre o relógio de antes e o de depois da gravação
    - sem marca ou com marca de outra sessão → `kit_turn_time` devolve vazio
    - dois lados sem conflito → `kit_merge_auto_to` deixa `KIT_MERGE_TREE` preenchida e `KIT_MERGE_WHY` vazio, e `git diff --name-only <árvore>` no merge real aberto não lista nada
    - dois lados com conflito (status 1) → `KIT_MERGE_TREE` preenchida e `KIT_MERGE_WHY` vazio
    - históricos sem ancestral comum → `KIT_MERGE_TREE` preenchida
    - git que sai com 129 no `merge-tree` → `KIT_MERGE_TREE` vazia e `KIT_MERGE_WHY` igual a `git sem merge-tree --write-tree (anterior ao 2.38)`
    - git que sai com 2 no `merge-tree` → `KIT_MERGE_WHY` igual a `erro do git merge-tree`
    - `kit_merge_sep_to` com instante vazio → `sem a marca do início do turno`
    - outro lado com commit de data do commit igual ou posterior ao instante → `outro lado com commit feito neste turno`
    - commit do outro lado com data do autor de 2020 e refeito com `--amend` depois do instante → `outro lado com commit feito neste turno`
    - outro lado inteiro anterior ao instante → `KIT_MERGE_TREE` preenchida e `KIT_MERGE_WHY` vazio
  - action: funções novas logo depois de `kit_turn_base` (molde de forma e comentário: `plugins/kit/scripts/lib.sh:1007`), com comentário ASCII e `Uso:`, `return 0` sempre e `2>/dev/null | tr -d '\r'` em toda saída do git. `kit_turn_time`: só com `kit_turn_mark` não vazio; gitdir como em `plugins/kit/scripts/lib.sh:997`; `date -r <arquivo> +%s` (idioma de `plugins/kit/scripts/lib.sh:1204`) e, se o resultado não for só dígitos, `stat -f %m <arquivo>`; validação como em `plugins/kit/scripts/lib.sh:1208`. `kit_merge_auto_to`: guarda a saída e o status do `git -C <repo> merge-tree --write-tree --allow-unrelated-histories <P1> <P2>`; aceita só status 0 ou 1 com a primeira linha hexadecimal de 40 ou 64 caracteres. Resultado em global no padrão `_to` (molde: `plugins/kit/scripts/lib.sh:558`). `kit_merge_sep_to`: `git -C <repo> log --format=%ct <P1>..<P2>` num awk que compara como número; só chama `kit_merge_auto_to` se a marca e as datas passarem. Testes: bloco novo em `g_guardas` depois do caso que começa em `tests/run-tests.sh:2204`, antes do comentário de `tests/run-tests.sh:2217`; funções chamadas direto como em `tests/run-tests.sh:1965`; os helpers `mg_new`, `mg_side`, `mg_prompt`, `mg_gate` e `mg_fakegit` das Interfaces nascem aqui, no estilo de `ad_prompt` e `ad_gate` (`tests/run-tests.sh:2142`); binário falso no molde de `tests/run-tests.sh:1299`, com o git real capturado por `command -v git` antes.
  - verify: `test` (`bash tests/run-tests.sh guardas`)
  - done: os casos novos de `kit_turn_time`, `kit_merge_auto_to` e `kit_merge_sep_to` passam em `bash tests/run-tests.sh guardas` e nenhum caso antigo do grupo falha
  - Evidência: `bash tests/run-tests.sh guardas` → 27 passaram, 0 falharam (3 casos novos de lib: kit_turn_time, kit_merge_auto_to, kit_merge_sep_to)
- [x] 2. Calcular na lib as linhas adicionadas sem o que veio de merge
  - files: `plugins/kit/scripts/lib.sh`, `tests/run-tests.sh`
  - behavior:
    - lista de merges ausente ou vazia → saída de `kit_added_lines_merge` idêntica à de `kit_added_lines` com os mesmos quatro argumentos
    - linha acrescentada pelo outro lado e intacta no arquivo atual → fora da saída
    - arquivo com conflito resolvido mantendo uma linha do outro lado e escrevendo uma nova → a linha do outro lado fica fora e a nova sai com o número do arquivo atual
    - linha própria inserida acima das linhas do outro lado → só a linha própria sai, e as do outro lado continuam fora apesar do deslocamento
    - linha do outro lado alterada no arquivo atual → sai com o número atual
    - linha commitada desde `<base>` em commit normal anterior ao merge, igual no resultado automático → sai
    - arquivo não rastreado → sai inteiro
    - dois merges na lista → as linhas dos dois lados ficam fora
    - arquivo com espaço no nome → tratado como os demais
  - action: funções novas logo depois de `kit_added_lines` (`plugins/kit/scripts/lib.sh:1018`). `kit_merge_lines` roda dois `git diff -U0` com as mesmas opções de `plugins/kit/scripts/lib.sh:1024` e os caminhos em lotes por `kit_path_batches` (`plugins/kit/scripts/lib.sh:1051`), cada um para um arquivo temporário: `<árvore>` contra a árvore de trabalho (trechos removidos e deslocamento) e `<P1>` contra `<árvore>` (linhas acrescentadas pelo outro lado, numeradas na árvore). Um awk POSIX lê os dois: do primeiro guarda, por arquivo (nome da linha `--- a/`), os trechos `@@ -a,b +c,d @@` (b e d valem 1 quando omitidos); para cada linha acrescentada `n` do segundo, descarta se algum trecho com b maior que 0 cobre `a <= n <= a+b-1`, senão imprime `n` mais a soma de `d-b` dos trechos cujo fim (a quando b é 0, senão a+b-1) é menor que `n`. Sem `X[k] = (k in X) ? ... : ...` (regra de `CONTRIBUTING.md:76`). `kit_added_lines_merge` chama `kit_added_lines` e tira as linhas cujo par `caminho<TAB>linha` saiu de `kit_merge_lines` para algum merge da lista. Testes no mesmo bloco de `g_guardas`, montando o repositório com `git_q` direto (molde: `tests/run-tests.sh:2188`), sem os helpers `mg_*`.
  - verify: `test` (`bash tests/run-tests.sh guardas`)
  - done: os casos novos de `kit_added_lines_merge` passam em `bash tests/run-tests.sh guardas`, e o caso "diff_deny conta linha commitada no turno e ignora a de antes" continua passando
  - Evidência: `bash tests/run-tests.sh guardas` → 27 passaram, 0 falharam (2 casos novos de kit_added_lines_merge; "diff_deny conta linha commitada no turno" ok)
- [x] Checkpoint wave 1: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh guardas` → 27 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado (1 MINOR corrigido: `--no-messages` citado nas Interfaces)

## Wave 2 — Gate: segunda lista com merge aberto
Paralelo: nenhum
Base: 84f7378024f33785431e67d5fae1b9629b3a33e0

- [x] 3. Montar no gate a segunda lista de alterados com merge aberto e usá-la no `coupled_changes`
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - merge aberto separável, um arquivo só do outro lado e um mesclado dos dois lados sem conflito, ambos casando `when` → exit 0 e saída sem `[merge]`
    - mesmo cenário com `notify.done` e `KIT_NOTIFY_DRY_RUN=1` → a notificação de concluído sai como num turno liberado sem merge
    - conflito não resolvido em arquivo que casa `when` → exit 2 citando o arquivo
    - conflito de modificado contra apagado ainda não mesclado no índice, com o arquivo igual ao resultado automático → exit 2 citando o arquivo
    - o mesmo conflito resolvido com `git add`, deixando o arquivo igual ao resultado automático → exit 0
    - conflito resolvido à mão casando `when`, sem `require` → exit 2 citando o arquivo
    - conflito resolvido pelo rerere (`rerere.enabled` e `rerere.autoupdate`) → exit 2 citando o arquivo
    - arquivo do outro lado editado à mão depois, casando `when` → exit 2 citando o arquivo
    - `when` disparado por arquivo editado à mão e `require` presente só em arquivo que veio do merge → exit 2
    - arquivo não rastreado criado durante o merge casando `when` → exit 2 citando o arquivo
    - commit normal no turno casando `when`, depois merge aberto que não toca nesse arquivo → exit 2 citando o arquivo
    - merge aberto antes do prompt, sem edição → exit 0; com edição manual casando `when` → exit 2
    - `verify_on_stop` com comando que falha e arquivo do outro lado em `source_globs` → exit 2
    - par de `key_parity` que veio do outro lado com chave divergente → exit 2 citando a chave
    - pasta-mãe com dois repositórios, merge aberto em um (arquivo do outro lado casando `when`) e edição normal violando a regra no outro → exit 2 citando só o arquivo do segundo
    - merge aberto cujo outro lado tem commit do turno → exit 2 citando o arquivo do outro lado
    - sem merge aberto → os casos atuais de `g_guardas` e as fixtures `verify-gate*.json` saem iguais
  - action: no laço de `plugins/kit/scripts/verify-gate.sh:71`, contar `k` de 1 na ordem de `REPOS` (a mesma de `dd_collect`, `plugins/kit/scripts/verify-gate.sh:324`) e manter `$TMPD/all` como hoje. Função local nova `own_changed <repo> <k>` devolve a segunda lista do repositório, grava `$TMPD/mg-<k>` e acrescenta `repositório<TAB>motivo` em `$TMPD/merge-notes`; a saída dela vai para `$TMPD/own` com o mesmo prefixo absoluto. Dentro dela: gitdir e HEAD num `git rev-parse --absolute-git-dir HEAD` (molde: `plugins/kit/scripts/lib.sh:981`); merge aberto é `<gitdir>/MERGE_HEAD` existir. Com uma linha no `MERGE_HEAD`, `kit_merge_sep_to <repo> "$(kit_turn_time <repo> "$SID")" <HEAD> <MERGE_HEAD>`: separável → a parte da árvore de trabalho vira `git diff --name-only <árvore>` mais os caminhos de `git ls-files -u` (campo depois do TAB, com `core.quotepath=off`), e `<HEAD><TAB><árvore>` entra em `mg-<k>`; não separável → parte de hoje e o motivo em `merge-notes`. Com mais de uma linha no `MERGE_HEAD`, parte de hoje e o motivo `merge com mais de dois pais`. Não rastreados e commitados (`turn_committed`, `plugins/kit/scripts/verify-gate.sh:61`) seguem como hoje. Sem merge aberto, a segunda lista é cópia da primeira, sem git a mais além do `rev-parse`. `$TMPD/dirs` passa a sair da união de `all` e `own`, e a saída antecipada de `[ -s "$TMPD/all" ] || finish` só vale com as duas vazias. Ao lado de `plugins/kit/scripts/verify-gate.sh:463`, derivar `$TMPD/orels` de `own` com `rels_under "$root" 0`; `run_coupled` troca `rels` por `orels` nas duas leituras (`plugins/kit/scripts/verify-gate.sh:306` e `:308`). `run_verify` e `is_changed` não mudam. Array novo sempre na forma `${a[@]+"${a[@]}"}`. Testes com os helpers `mg_*`, regra `{"coupled_changes":[{"when":["db/**"],"require":["migrations/**"],"message":"Schema exige migração."}]}` e asserção no molde de `tests/run-tests.sh:2188`; pasta-mãe no molde de `tests/run-tests.sh:2204`; notificação no molde de `tests/fixtures/verify-gate-notify.json`.
  - verify: `test` (`bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate`)
  - done: os casos novos de merge aberto com `coupled_changes` passam em `bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate` termina sem falha
  - Evidência: `bash tests/run-tests.sh guardas` → 42 passaram, 0 falharam (15 casos novos de merge aberto); `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam; com o `verify-gate.sh` do HEAD, 9 dos casos novos falham
- [x] Checkpoint wave 2: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh guardas` → 42 passaram, 0 falharam; `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado (1 MINOR: troca de nome de `own_changed` registrada em Decisões)

## Wave 3 — Gate: linha `[merge]` e `diff_deny` com merge aberto
Paralelo: nenhum
Base: 2b71c597684ec4078c79ac23c247f4a03c85c013

- [x] 4. Avisar na mensagem de bloqueio quando um merge não pôde ser separado
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - commit feito no turno numa branch, depois merge aberto dessa branch com o arquivo dele casando `when` → exit 2 com `[merge] não foi possível separar o que veio do merge em <repositório>: outro lado com commit feito neste turno`
    - commit de 2020 de uma branch refeito no turno com `--amend`, depois merge aberto dessa branch com o arquivo dele casando `when` → exit 2 com a linha `[merge]` e "outro lado com commit feito neste turno"
    - merge aberto e gate chamado com outro `session_id` → exit 2 com a linha `[merge]` e "sem a marca do início do turno"
    - `git` falso que sai com 129 no `merge-tree`, arquivo do outro lado casando `when` → exit 2 com a linha `[merge]` e "git sem merge-tree --write-tree (anterior ao 2.38)"
    - `git` falso que sai com 2 no `merge-tree` → exit 2 com a linha `[merge]` e "erro do git merge-tree"
    - merge aberto de três lados (`git merge --no-commit` de duas branches) com arquivo do outro lado casando `when` → exit 2 com a linha `[merge]` e "merge com mais de dois pais"
    - `stop_hook_active` verdadeiro com merge não separável e regra violada → exit 0 e `systemMessage` com a linha `[merge]`
    - merge não separável sem nenhuma regra violada → exit 0 e saída sem `[merge]`
    - dois repositórios com merge não separável pelo mesmo motivo e regra violada → duas linhas `[merge]`, uma por repositório
    - exit 2 com a linha `[merge]` → o stderr tem uma única linha começando por `kit verify-gate:`
    - falha de comando com saída acima do limite junto com a linha `[merge]` → a mensagem tem no máximo 10.000 caracteres e a linha `[merge]` está presente
  - action: no bloco final (`plugins/kit/scripts/verify-gate.sh:503`), depois de montar `report`, ler `$TMPD/merge-notes` com `sort -u`, formatar cada linha com `repo_name` (a função é definida em `plugins/kit/scripts/verify-gate.sh:102`, depois do laço de repositórios; por isso `merge-notes` guarda o caminho e a formatação fica aqui) e anexar ao `report` depois de uma linha em branco, para sair nos dois ramos (stderr e `systemMessage`). Descontar o tamanho dessas linhas do orçamento de `fit_fails` (`plugins/kit/scripts/verify-gate.sh:506`). A linha não começa por `kit verify-gate:`. Mensagem com acento, como as demais do gate (`plugins/kit/scripts/verify-gate.sh:316`). Testes com `mg_fakegit` e, para o `systemMessage`, o segundo argumento de `mg_gate`; corte de mensagem no molde de `tests/fixtures/verify-gate.json:39`.
  - verify: `test` (`bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate`)
  - done: os casos novos da linha `[merge]` passam em `bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate` termina sem falha
  - Evidência: `bash tests/run-tests.sh guardas` → 57 passaram, 0 falharam (10 casos novos da linha `[merge]`); `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam
- [x] 5. Contar no `diff_deny` só as linhas que o turno escreveu durante um merge aberto
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - merge aberto separável, linha proibida em arquivo que veio só do outro lado → exit 0
    - arquivo com conflito resolvido mantendo a linha proibida do outro lado → exit 0
    - linha proibida escrita na resolução do conflito → exit 2 com `arquivo:linha` do arquivo atual, sem citar linha do outro lado
    - arquivo do outro lado editado à mão com linha proibida → exit 2 citando só a linha da edição
    - commit normal no turno com linha proibida, depois merge aberto separável → exit 2 citando a linha
    - arquivo não rastreado com linha proibida criado durante o merge → exit 2 citando a linha
    - merge aberto não separável com linha proibida do outro lado → exit 2 citando a linha
    - regra com `files` e linha proibida da resolução em arquivo fora dos globs → exit 0
  - action: em `dd_collect`, ler `$TMPD/orels` no lugar de `rels` (`plugins/kit/scripts/verify-gate.sh:342`) e trocar a chamada de `kit_added_lines` (`plugins/kit/scripts/verify-gate.sh:350`) por `kit_added_lines_merge` com `"$TMPD/mg-$idx"` como quinto argumento; o `idx` é o mesmo `k` da tarefa 3. Em `run_diff_deny`, os candidatos saem de `orels` (`plugins/kit/scripts/verify-gate.sh:375` e `:377`). Testes com os helpers `mg_*`, regra `{"diff_deny":[{"pattern":"^proibido","message":"Linha proibida."}]}` e asserção de `arquivo:linha` no molde de `tests/run-tests.sh:2188`.
  - verify: `test` (`bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate`)
  - done: os casos novos de `diff_deny` com merge aberto passam em `bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate` termina sem falha
  - Evidência: `bash tests/run-tests.sh guardas` → 57 passaram, 0 falharam (5 casos novos de `diff_deny` com merge aberto); `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam (inclui as 16 fixtures de `diff_deny`)
- [x] Checkpoint wave 3: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh guardas` → 57 passaram, 0 falharam; `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado (1 MINOR anotado: o caso de falha longa passaria mesmo sem descontar as linhas `[merge]` do orçamento)

## Wave 4 — Gate: merge commitado no intervalo
Paralelo: nenhum
Base: fd727e3eaa92ba8530708ba6c1f38596409408da

- [x] 6. Separar o que veio de commit de merge do intervalo
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - merge commitado no turno sem conflito, arquivo do outro lado casando `when` → exit 0
    - merge commitado no turno com conflito resolvido casando `when` → exit 2 citando o arquivo
    - merge commitado com conflito resolvido, seguido de commit normal em outro arquivo, os dois casando `when` → exit 2 citando os dois e nenhum outro arquivo do outro lado
    - `diff_deny` com merge commitado, linha proibida vinda do outro lado → exit 0
    - `diff_deny` com merge commitado, linha proibida escrita na resolução → exit 2 com `arquivo:linha` do arquivo atual
    - fast-forward no turno trazendo um commit de merge, com o arquivo que casa `when` vindo só por esse merge → exit 0
    - fast-forward trazendo o commit de merge e um commit direto que casa `when` → exit 2 citando só o arquivo do commit direto
    - commit feito no turno numa branch e merge dessa branch commitado → exit 2 citando o arquivo, com a linha `[merge]` e "outro lado com commit feito neste turno"
    - merge commitado separável e, depois, merge aberto separável no mesmo turno, cada um trazendo arquivo que casa `when` → exit 0
    - início do turno que não é ancestral do HEAD, com commit de merge entre os dois → cobra pelo diff único de hoje, sem a linha `[merge]`
    - commits no turno sem nenhum merge → o caso "commit dentro do turno é verificado" continua passando
  - action: em `own_changed`, com a marca (`kit_turn_mark`) não vazia, diferente do HEAD e ancestral dele (`git merge-base --is-ancestor`), listar os merges do intervalo com `git rev-list --first-parent --merges --parents <marca>..HEAD`. Para cada um com exatamente dois pais, `kit_merge_sep_to` com o mesmo instante da tarefa 3: separável → `<P1><TAB><árvore>` em `mg-<k>` e, para a lista, `git diff --name-only <árvore> <merge>`; não separável → motivo em `merge-notes`. Merge com outro número de pais fica como não separável nesta tarefa (o motivo entra na tarefa 7). Com pelo menos um separável, a parte "commitados" vira a união dessas listas com a de todos os outros commits do intervalo, tirada de um único `git log --first-parent -m --name-only --format='#%H' <marca>..HEAD` cujo awk descarta os blocos dos merges separáveis; sem nenhum, segue o diff único de `turn_committed` (`plugins/kit/scripts/verify-gate.sh:61`). `$TMPD/all` não muda. Testes com os helpers `mg_*`; fast-forward montado com uma branch que recebe o merge antes do prompt e `git merge --ff-only` depois dele.
  - verify: `test` (`bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate`)
  - done: os casos novos de merge commitado e de fast-forward passam em `bash tests/run-tests.sh guardas` e `bash tests/run-tests.sh verify-gate` termina sem falha
  - Evidência: `bash tests/run-tests.sh guardas` → 67 passaram, 0 falharam (10 casos novos de merge commitado, fast-forward e início fora do histórico; 452s); `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam
- [x] Checkpoint wave 4: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh guardas` → 68 passaram, 0 falharam (376s); `bash tests/run-tests.sh verify-gate` → 85 passaram, 0 falharam
  - Revisão: kit:code-reviewer → 2 MAJOR e 2 MINOR corrigidos (teste da linha escrita na resolução do merge commitado; erro de git no meio da separação passa a cobrar tudo; cabeçalho do `git log` estrito; `log.showSignature` desligado), aprovado na 2ª rodada

## Wave 5 — Gate: limites do intervalo
Paralelo: nenhum
Base: 9c8d8280d9935fc64815e7146b7d827091cf4b42

- [x] 7. Cobrar inteiro o merge de três pais e parar de separar acima de 20 merges
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - dois merges no intervalo, um separável e um de três pais, cada um trazendo um arquivo que casa `when` → exit 2 citando só o arquivo do merge de três pais, com a linha `[merge]` e "merge com mais de dois pais"
    - 21 commits de merge no intervalo, com arquivo do outro lado casando `when` → exit 2 citando o arquivo, com a linha `[merge]` e "mais de 20 merges desde o início do turno"
    - 20 commits de merge separáveis no intervalo, com arquivo do outro lado casando `when` → exit 0
    - 21 commits de merge no intervalo e um merge aberto separável → o arquivo que veio só pelo merge aberto não é citado
    - dois merges do intervalo não separáveis pelo mesmo motivo → uma única linha `[merge]` para o repositório
  - action: em `own_changed`, contar as linhas do `git rev-list --first-parent --merges --parents` da tarefa 6: acima de 20, não testar nenhum merge do intervalo, não gravar linha deles em `mg-<k>`, manter o diff único de `turn_committed` (`plugins/kit/scripts/verify-gate.sh:61`) e gravar o motivo `mais de 20 merges desde o início do turno` em `merge-notes`; o tratamento do merge aberto (tarefa 3) não muda. Merge com mais de dois pais grava o motivo `merge com mais de dois pais` e contribui com o diff contra o primeiro pai, pelo `git log` da tarefa 6. Testes com os helpers `mg_*`; os 21 merges saem de um laço com `mg_side` e `git merge --no-ff`, e o de três pais de `git merge` com duas branches.
  - verify: `test` (`bash tests/run-tests.sh`, suíte inteira em segundo plano)
  - done: os casos novos de três pais e do teto passam e `bash tests/run-tests.sh` termina sem falha
  - Evidência: `bash tests/run-tests.sh` → 1135 passaram, 0 falharam (664s), inclusive os 4 casos novos de três pais e do teto e as checagens estáticas de bash 3.2
- [x] Checkpoint wave 5: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh` → 1135 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado

## Wave 6 — Docs e versão
Paralelo: nenhum
Base: b9e2f4a69c78d39967fb5844f227c76cfe1bef14

- [x] 8. Documentar o gate com merge e publicar como 0.10.13
  - files: `docs/reference.md`, `docs/design.md`, `CHANGELOG.md`, `plugins/kit/.claude-plugin/plugin.json`, `tests/run-tests.sh`
  - behavior:
    - `docs/reference.md` sem `[merge]` ou sem "resultado automático" → o caso estático novo falha
    - `docs/design.md` sem a decisão que cita `merge-tree` → o caso estático novo falha
    - versão do `plugin.json` sem seção `## <versão>` no `CHANGELOG.md` → o caso estático novo falha
    - `plugin.json` em 0.10.13 → `claude plugin validate` passa
  - action: `docs/reference.md`: em "Checks de domínio" (`docs/reference.md:97`), corrigir a frase dos alterados (hoje omite os commitados desde o início do turno) e descrever o que muda para `coupled_changes` e `diff_deny` com merge aberto e com commit de merge no intervalo, inclusive em "Linhas adicionadas" (`docs/reference.md:106`); na linha do `verify-gate.sh` da tabela de hooks (`docs/reference.md:339`), acrescentar a linha `[merge]`, os seis motivos e um "Não cobre:" com fast-forward, troca de branch, rebase, cherry-pick, `merge --squash`, opção de estratégia e commit do turno no outro lado. `docs/design.md`: decisão nova logo depois de "Gate espera os subagents" (`docs/design.md:63`), no formato de bullet de uma linha com título em negrito, "Merge não é mudança do turno; na dúvida, cobra.", com a nota de que o `git merge-tree --write-tree` grava árvores e blobs soltos no `.git` a cada Stop com merge e que o `git gc` limpa. `CHANGELOG.md`: seção `## 0.10.13` acima de `CHANGELOG.md:7`, no formato das anteriores. `plugins/kit/.claude-plugin/plugin.json:3`: `0.10.13`. Caso estático novo em `g_estaticas` no molde de `tests/run-tests.sh:2251`, lendo a versão do `plugin.json` com `jq` em vez de fixar o número. Docs em português com acento; nada de caminho da máquina, nome de projeto pessoal ou menção a IA.
  - verify: `test` (`bash tests/run-tests.sh`, suíte inteira em segundo plano)
  - done: o caso estático novo passa, `claude plugin validate` passa com a versão 0.10.13 e `bash tests/run-tests.sh` termina sem falha
  - Evidência: `bash tests/run-tests.sh` → 1136 passaram, 0 falharam (660s), com "docs: gate com merge documentado e versão do plugin no CHANGELOG" e `claude plugin validate plugins/kit` ok
- [x] Checkpoint wave 6: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh` → 1136 passaram, 0 falharam (642s)
  - Revisão: kit:code-reviewer → aprovado (3 MINOR de texto corrigidos: squash separado da opção de estratégia no "Não cobre", número de `merge-tree` por Stop, motivo de erro no CHANGELOG; `mg-<k>` do merge commitado gravado só com a separação completa)

## Wave final — revisão e verificação
- [x] F1. Revisão independente: `kit:code-reviewer` e `kit:security-reviewer` sobre todos os arquivos alterados
  - Evidência: diff `3cebff6..277275b`; code-reviewer: 2 MAJOR (erro do `git log` das datas e erro dos diffs do `kit_merge_lines` engolidos); security-reviewer: aprovado com 1 MINOR (`MERGE_HEAD` sem validação de hex)
- [x] F2. Corrigir BLOCKER e MAJOR e repetir a revisão, no máximo 3 rodadas por revisor; se sobrar algum, perguntar ao usuário
  - Evidência: os 2 MAJOR e o MINOR corrigidos, com 2 casos novos (git falso no `log` e no `diff`); rodada 2 (`3cebff6..c9f9da4`): code-reviewer aprovado, security-reviewer aprovado
- [x] F3. Verificação ponta a ponta da SPEC: conferir que os 19 casos do passo 1 existem no grupo `guardas`; `bash tests/run-tests.sh guardas` verde; `bash tests/run-tests.sh verify-gate` verde, com as fixtures sem edição; suíte inteira `bash tests/run-tests.sh` verde, em segundo plano, com `claude plugin validate` sem erro na versão 0.10.13
  - Evidência: os 19 casos do passo 1 da SPEC estão entre os 46 casos `verify-gate merge*` do grupo `guardas`; `git status` sem mudança em `tests/fixtures/`; `bash tests/run-tests.sh` (inclui `guardas` e as 85 fixtures `verify-gate*`) → 1138 passaram, 0 falharam (656s), com `claude plugin validate plugins/kit` ok em 0.10.13

## Decisões
- 2026-12-02 · kit · linhas do `diff_deny` por subtração: o diff único do início do turno ao arquivo atual (`kit_added_lines`) menos as linhas que o outro lado de cada merge separável acrescentou e que seguem intactas no arquivo atual — a SPEC deixa a montagem para o plano; dá o número da linha atual sem refazer commit a commit e custa dois `git diff` por merge; documentado em `docs/reference.md` pela tarefa 8.
- 2026-12-02 · kit · o instante do início do turno é o mtime de `<gitdir>/kit-turn-head` — o formato `<session_id> <commit>` documentado em `docs/reference.md` não muda, o prompt não ganha processo e o gate adiado já preserva o arquivo.
- 2026-12-02 · kit · o teste de merge separável segue a ordem marca, datas, `merge-tree` — o mais barato primeiro; o motivo mostrado é o do primeiro teste que falha.
- 2026-12-02 · kit · status 129 do `git merge-tree` vira "git sem merge-tree --write-tree (anterior ao 2.38)" e os demais erros viram "erro do git merge-tree" — 129 é a saída de uso do git que não conhece a opção.
- 2026-12-02 · kit · com merge separável no intervalo, os arquivos dos outros commits saem de um único `git log --first-parent -m --name-only` — commit a commit como a SPEC pede, com um processo só.
- 2026-12-02 · kit · as raízes de kit.json saem da união das duas listas — arquivo cuja resolução devolve a versão do HEAD difere do resultado automático e entra na segunda lista sem estar na primeira.
- 2026-12-02 · kit · as linhas `[merge]` ficam depois das falhas numeradas e o tamanho delas sai do orçamento de corte — a mensagem continua cabendo em 10.000 caracteres e com uma única linha `kit verify-gate:`.
- 2026-12-02 · kit · arquivo com conflito ainda aberto não tem tratamento próprio no `diff_deny` — medido no git 2.49: o `git diff` contra a árvore devolve as linhas do arquivo com marcadores, como hoje contra o HEAD.
- 2026-12-02 · kit · os casos de teste usam `TMPDIR` fora do repositório — com `TMPDIR` dentro dele, o cache `kit-repos-<sessão>` vira arquivo não rastreado e entra na lista.
- 2026-12-02 · kit · as funções novas da lib têm teste direto, além dos casos pelo gate — as tarefas da wave 1 fecham sozinhas, e a suíte já chama função da lib assim.
- 2026-12-02 · kit · caso estático novo confere os docs e a seção da versão no CHANGELOG — os docs não tinham teste, e o número da versão não fica fixo no teste.
- 2026-12-02 · kit · `verify` das tarefas 1 a 6 roda `test` filtrado por grupo; tarefas 7 e 8 e o F3 rodam a suíte inteira — a suíte leva de 6 a 10 minutos e as checagens estáticas só rodam sem filtro; o `kit.json` não tem `build`, `lint`, `typecheck` nem `smoke`, então a wave final não tem F4.

- 2026-12-02 · kit · `own_changed` virou `merge_open_part <repo> <k>` (só a parte da árvore de trabalho com merge aberto) mais a montagem de `own` no laço de repositórios, com as partes em `$TMPD/p-wt`, `p-un` e `p-co`; onde as tarefas 6 e 7 dizem `own_changed`, vale a parte "commitados" (`p-co`) do laço — as três partes saem dos mesmos arquivos para `all` e `own`, sem rodar git duas vezes.
- 2026-12-02 · kit · falha do `git log` que lê as datas do outro lado usa o motivo `erro do git merge-tree` — é erro de git ao separar o merge, e a lista de motivos da SPEC fica sem texto novo; o merge é cobrado inteiro.
- 2026-12-02 · kit · `kit_path_batches` passa a deixar `KIT_BATCH_FAIL` em 1 quando algum lote falha, sem mudar o status de saída — os usos atuais seguem iguais e o `kit_merge_lines` deixa de tirar linhas quando um dos diffs falha.
- 2026-12-02 · kit · `MERGE_HEAD` com conteúdo que não é hexadecimal é tratado como merge ausente (cobra tudo, sem linha `[merge]`) — nunca chega ao git como argumento.

## Riscos
- Mapeamento de número de linha entre a árvore do merge e o arquivo atual errado em trecho de borda (inserção no topo, arquivo apagado, trecho sem contagem) — casos de deslocamento, de linha alterada e de conflito resolvido na tarefa 2; na dúvida o awk mantém a linha na saída (cobra).
- Commit e marca no mesmo segundo — os testes fixam as datas do outro lado em 2020; no uso real o empate conta como commit do turno (cobra).
- `date -r <arquivo>` não existe no `date` BSD e o CI de macOS usa o do coreutils — `kit_turn_time` cai para `stat -f %m`; sem instante o merge não é separado (cobra).
- Custo no Windows: dezenas de casos com merge no grupo `guardas`, um deles com 21 merges, e o grupo tem casos com limite de tempo — rodar o grupo sozinho antes de concluir regressão; não editar `tests/run-tests.sh` com a suíte rodando.
- Checagens estáticas (recursos de bash 4, expansão de array, palavras de comando de stack nos scripts, awk POSIX) só rodam com a suíte inteira — a tarefa 7 fecha os scripts com a suíte inteira antes dos docs.
- `core.autocrlf=true` no Windows não é exercitado pela suíte, que força `false` — o diff contra a árvore do `merge-tree` usa o mesmo caminho do diff contra o HEAD; diferença de fim de linha cai em "cobra o que diferir".
- Os hooks ativos na sessão são os da versão instalada do plugin — a mudança é validada só pela suíte, não pelo uso.
- Repositório público — docs, CHANGELOG e testes sem caminho da máquina, e-mail, nome de projeto pessoal ou menção a IA.
