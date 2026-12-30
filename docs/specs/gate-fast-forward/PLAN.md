# Plano: Gate com fast-forward e troca de branch no turno
Base do plano: 1f49af2c4d3909a7c22d349667ef1ee6501e5069
Spec: ./SPEC.md

## must_haves
### truths
- Sem marca do turno desta sessão, com HEAD igual à marca ou com `HEAD ^<marca>` vazio (reset para trás, `switch` e volta sem commit), o gate faz o que faz na v0.10.13 e não lê o reflog.
- Sem commit com data anterior ao instante da marca na cadeia do primeiro pai (inclusive depois de `commit --amend` sem nada de fora), ou com todos os candidatos criados por entrada de criação do reflog do turno, o gate faz o que faz na v0.10.13, sem linha `[head]`.
- Commit refeito com `--amend`, `revert`, merge do turno e conflito resolvido e commitado no turno contam como commits do turno mesmo com data anterior à marca.
- Com merge separável do turno acima do ponto de partida, o `diff_deny` não cobra as linhas do pull nem as do outro lado do merge, e cobra as do commit do turno.
- `git pull` em fast-forward sem commit do turno, com arquivo do pull casando `when` de `coupled_changes`, libera (exit 0): a parte "commitados" fica vazia e só o working tree é cobrado.
- `git pull` em fast-forward seguido de commit do turno que casa `when` bloqueia (exit 2) citando só o arquivo do commit do turno.
- Com pull e commit do turno no mesmo arquivo, `diff_deny` com padrão que casa só a linha do pull libera; com padrão que casa a linha do commit do turno bloqueia, com o número de linha atual.
- Commit do turno numa branch nova, `switch` de volta e `merge` em fast-forward dessa branch continua cobrado.
- `switch` para branch de outra pessoa e commit do turno nela: só o arquivo do commit do turno é cobrado.
- Commit do turno, `switch` para outra branch e volta: o commit do turno continua cobrado.
- `git pull` em fast-forward e depois `git merge --no-ff` separável no mesmo turno: nem os commits do pull nem o outro lado do merge são cobrados.
- `git merge --no-ff` separável no turno sem movimento alheio do HEAD dá o resultado da v0.10.13.
- Commit do turno numa feature antiga, `switch` para a main e `merge --no-ff` dessa feature: cobra tudo, inclusive os commits antigos da feature, com a linha `[merge]` da v0.10.13.
- `switch` para branch divergente ou sem história em comum com a marca: os commits antigos dela são de fora e não são cobrados; não há teto nem motivo novo.
- `git stash` e `git stash pop` no turno, com candidato a commit de fora, não impedem a separação.
- Commit do turno seguido de `reset` para um commit de fora que não o contém: a parte "commitados" fica vazia.
- Commit do turno com `GIT_COMMITTER_DATE` anterior à marca continua cobrado (do turno pelo reflog).
- Commit de fora com data igual ou posterior ao instante da marca é cobrado.
- Com candidato a commit de fora e sem conseguir separar, o gate cobra como na v0.10.13 e, só quando bloqueia, acrescenta depois das falhas `[head] não foi possível separar os commits que vieram de fora em <repositório>: <motivo>`, uma linha por repositório e motivo, com os cinco motivos de texto fixo da SPEC.
- Gate que passa não imprime linha `[head]`; com `stop_hook_active` a linha vai no `systemMessage`; o tamanho dela é descontado do orçamento do `fit_fails`.
- Com vários repositórios, cada um é separado por conta própria e a linha `[head]` cita o repositório pelo nome relativo à pasta da sessão.
- `verify_on_stop` e `key_parity` continuam vendo a lista inteira (marca até HEAD, working tree e não rastreados).
- Merge aberto (`MERGE_HEAD`) no mesmo turno de um pull em fast-forward continua separado; a parte "commitados" é a do ponto de partida.
- As fixtures `tests/fixtures/verify-gate*.json` passam sem edição e os casos `verify-gate merge*` continuam verdes.
- `docs/reference.md` e `docs/design.md` descrevem o comportamento novo, e a versão `0.10.14` está no `plugin.json` e no `CHANGELOG.md`, aceita pelo `claude plugin validate`.

### artifacts
- `plugins/kit/scripts/lib.sh` — `kit_head_sep_to`: ponto de partida ou motivo de não separar.
- `plugins/kit/scripts/verify-gate.sh` — parte "commitados" de `$TMPD/own` e base do `diff_deny` pelo ponto de partida; linha `[head]` no relatório.
- `docs/reference.md` — Checks de domínio (commits de fora, linha `[head]`, motivos, base do `diff_deny`) e "Não cobre" da linha do `verify-gate.sh`.
- `docs/design.md` — decisão nova ao lado de "Merge não é mudança do turno; na dúvida, cobra."
- `CHANGELOG.md` e `plugins/kit/.claude-plugin/plugin.json` — versão `0.10.14`.

### tests
- `tests/run-tests.sh` (grupo `guardas`, casos `kit_head_sep_to ...`) — a função da lib: silêncio, ponto de partida, cada um dos cinco motivos, delimitação das entradas do turno no reflog, `<ação>`.
- `tests/run-tests.sh` (grupo `guardas`, casos `verify-gate head ...`) — cada caso de borda da SPEC no gate: os que liberam, os três do lado perigoso, `diff_deny`, merge no mesmo turno, lista inteira de `verify_on_stop` e `key_parity`, linha `[head]` por motivo e por repositório, `systemMessage`, orçamento, gate que passa sem `[head]`.
- `tests/run-tests.sh` (grupo `estaticas`) — literais do comportamento novo em `docs/reference.md` e `docs/design.md`; `## 0.10.14` no `CHANGELOG.md`; bash 3.2; `claude plugin validate`.
- `tests/fixtures/verify-gate*.json` — sem edição; cobrem o caminho sem marca.

## Interfaces
- `kit_head_sep_to <repo> <marca> <instante> <HEAD>` em `lib.sh` — tarefa 1; consumida pela tarefa 2. Zera na entrada e preenche as globais `KIT_HEAD_START` (sha do ponto de partida; vazio quando não separa ou quando não há o que separar) e `KIT_HEAD_WHY` (motivo; vazio em silêncio). Retorna sempre 0. Três desfechos: silêncio (`START` e `WHY` vazios, vale a v0.10.13), separa (`START` preenchido, `WHY` vazio), não separa (`START` vazio, `WHY` preenchido).
- Cadeia: `git -C <repo> rev-list --first-parent --timestamp <HEAD> ^<marca>`, uma linha `<data do commit> <sha>` por commit, do HEAD para trás. Falha do comando: `WHY="erro do git ao ler o histórico"`. Saída vazia, `<marca>` vazia, `<instante>` vazio ou `<HEAD>` igual à `<marca>`: silêncio, sem rodar o reflog.
- Candidato: commit da cadeia com data menor que `<instante>`. Sem candidato: silêncio, sem ler o reflog.
- Reflog: `git -c log.showSignature=false -C <repo> log -g --date=unix --format='%H %gd %gs' -n 201 HEAD`, mais nova primeiro; `%gd` vem como `HEAD@{<epoch>}`. Falha do comando: `erro do git ao ler o histórico`. Saída vazia: `reflog do HEAD vazio ou desligado`.
- Entradas do turno: da mais nova para a mais antiga, até a primeira (exclusive) com `%H` igual à `<marca>` e horário menor ou igual ao `<instante>`; fim do reflog sem essa entrada: todas as lidas são do turno. Se as 201 lidas são todas do turno (nenhuma é a de parada): `mais de 200 entradas no reflog desde o início do turno`.
- Classificação de `%gs` das entradas do turno, pelo prefixo: criação (`commit: `, `commit (amend): `, `commit (initial): `, `commit (merge): `, `revert: `, e primeira palavra `pull` ou `merge` com `: Merge made by ` e sem `(` antes desse trecho); movimento (`checkout: moving from `, `reset: moving to `, e primeira palavra `pull` ou `merge` terminando em `: Fast-forward`, sem `(` antes desse final). Antes dessas regras: entrada cujo trecho antes do primeiro `:` tem a palavra `rebase`, `--rebase`, `-r` ou uma que começa por `--rebase=` nunca é reconhecida, nem quando termina em `: Fast-forward` (`pull --rebase: Fast-forward` cobra tudo). Qualquer entrada não reconhecida: `entrada do reflog não reconhecida (<ação>)`, com `<ação>` = `rebase` quando o trecho antes do primeiro `:` tem uma dessas palavras, senão a primeira palavra em minúsculas só com letras e `-`.
- Commit do turno: data maior ou igual ao `<instante>` ou sha em entrada de criação do turno. De fora: os demais da cadeia. Sem commit de fora: silêncio. Ponto de partida: o primeiro commit de fora do HEAD para trás (o próprio HEAD quando não há commit do turno no topo). Commit do turno abaixo do ponto de partida: `commit do turno no meio dos commits de fora`.
- `$TMPD/hb-<k>` em `verify-gate.sh` — base da parte "commitados" e do `diff_deny` do k-ésimo repositório (ponto de partida, ou a marca; vazio sem marca). Tarefa 2 grava no laço dos repositórios e lê no `dd_collect`.
- `$TMPD/head-notes` em `verify-gate.sh` — linhas `repositorio<TAB>motivo`. Tarefa 3 grava no laço e lê no relatório.
- Linha do relatório: `[head] não foi possível separar os commits que vieram de fora em <repo_name>: <motivo>` — tarefa 3. Motivos: `reflog do HEAD vazio ou desligado`, `entrada do reflog não reconhecida (<ação>)`, `mais de 200 entradas no reflog desde o início do turno`, `commit do turno no meio dos commits de fora`, `erro do git ao ler o histórico`.
- Helpers de teste em `tests/run-tests.sh` — tarefa 1 cria; tarefas 2 e 3 usam: `hd_new <nome> <kit.json>` (upstream `U` com commit inicial de 2020, clone em `G`, `MT`), `hd_up <arquivo> <conteudo>` (commit com data `MG_OLD` no upstream), `hd_lib <funcao> [args...]` (imprime `saida|KIT_HEAD_START|KIT_HEAD_WHY`).

## Wave 1 — função da lib
Paralelo: nenhum
Base: 1f49af2c4d3909a7c22d349667ef1ee6501e5069

- [x] 1. Criar `kit_head_sep_to` na lib, com os helpers de teste de upstream e os casos da função
  - Evidência: `bash tests/run-tests.sh guardas` → 105 passaram, 0 falharam (31 casos `kit_head_sep_to`); `bash tests/run-tests.sh --changed` (suíte inteira) → 1169 passaram, 0 falharam, inclusive `bash 3.2` das estáticas
  - files: `plugins/kit/scripts/lib.sh`, `tests/run-tests.sh`
  - behavior:
    - `<marca>` vazia, `<instante>` vazio ou `<HEAD>` igual à `<marca>` → `START` e `WHY` vazios, sem chamar o git
    - cadeia `<HEAD> ^<marca>` vazia (reset para trás) → `START` e `WHY` vazios
    - cadeia só com commits de data igual ou posterior ao instante → `START` e `WHY` vazios, sem ler o reflog (com reflog apagado o resultado é o mesmo)
    - pull em fast-forward de commits de 2020, sem commit do turno → `START` igual ao `<HEAD>`
    - pull em fast-forward e depois commit do turno → `START` igual ao topo do pull
    - commit do turno com `GIT_COMMITTER_DATE` de 2020 depois do pull → `START` igual ao topo do pull (o commit conta como do turno)
    - todos os candidatos criados no turno (só commits do turno com data de 2020) → `START` e `WHY` vazios
    - `commit --amend` no turno do commit do topo, sem nada de fora → `START` e `WHY` vazios
    - depois do pull, `commit --amend` do topo com `GIT_COMMITTER_DATE` de 2020 → o commit refeito conta como do turno (`START` igual ao commit de fora logo abaixo dele)
    - depois do pull, `git revert` com `GIT_COMMITTER_DATE` de 2020 → conta como do turno (`START` igual ao topo do pull)
    - depois do pull, `merge --no-ff` e merge com conflito resolvido e commitado, os dois com `GIT_COMMITTER_DATE` de 2020 → contam como do turno (`START` igual ao topo do pull)
    - `git pull --rebase` sem commit local (entrada `pull --rebase: Fast-forward`) → `WHY` = `entrada do reflog não reconhecida (rebase)`
    - entrada `pull --rebase (pick): <assunto terminado em ": Fast-forward">` → `WHY` = `entrada do reflog não reconhecida (rebase)`
    - `merge` em fast-forward de branch chamada `rebase-fix` (entrada `merge rebase-fix: Fast-forward`) → movimento, separa
    - entrada `pull (start): checkout <sha>` (pull com `pull.rebase=true`) → `WHY` = `entrada do reflog não reconhecida (pull)`
    - `git stash` e `git stash pop` no turno depois do pull → `START` igual ao `<HEAD>`
    - `<marca>` fora da história do `<HEAD>` (branch divergente e branch sem história em comum, commits de 2020) → `START` igual ao `<HEAD>`
    - `.git/logs/HEAD` apagado com candidato → `WHY` = `reflog do HEAD vazio ou desligado`
    - `git cherry-pick` no turno com candidato → `WHY` = `entrada do reflog não reconhecida (cherry-pick)`
    - `git pull --rebase` com commit local (entradas `pull --rebase (start)`) → `WHY` = `entrada do reflog não reconhecida (rebase)`
    - 201 entradas do turno no reflog com candidato → `WHY` = `mais de 200 entradas no reflog desde o início do turno`; com 200 entradas do turno e a de parada logo abaixo, separa
    - commit do turno abaixo de commit de fora na cadeia → `WHY` = `commit do turno no meio dos commits de fora`
    - git falso que falha em `rev-list` ou em `log` → `WHY` = `erro do git ao ler o histórico`
    - entrada anterior ao turno que aponta para a marca no mesmo segundo do instante → fica fora das entradas do turno (commit de 2020 criado antes do prompt no mesmo repositório continua de fora)
    - commit do turno com data de 2020 e assunto terminado em `: Fast-forward` depois do pull → conta como criação (`START` igual ao topo do pull)
  - action: função nova logo depois de `kit_merge_sep_to`, no molde dela (`plugins/kit/scripts/lib.sh:1050-1072`): globais zeradas na entrada, retorno 0, erro de git pelo status da substituição de comando (`lib.sh:1063-1066`), comparação de datas em awk (`lib.sh:1067`), `tr -d '\r'` em toda saída do git, comentário de uso em ASCII e motivos com acento. Seguir a seção Interfaces à risca (comandos, regra de parada, classificação por prefixo, `<ação>`). Sem arquivo temporário e sem array associativo: as duas saídas capturadas vão para um awk só pelo stdin, separadas por uma linha marcadora; `<ação>` em minúsculas com `tr`, nunca `${x,,}`. Nos testes, depois do último caso de merge e antes do bloco `# ts-lsp:` (`tests/run-tests.sh:2617-2619`): helpers `hd_new`, `hd_up` e `hd_lib` no molde de `mg_new`, `mg_side` e `mg_lib` (`tests/run-tests.sh:2221-2260`), reusando `git_q`, `MG_OLD`, `mg_prompt` e `mg_fakegit`; casos da lib no molde de `tests/run-tests.sh:2289-2308`, com nome começando por `kit_head_sep_to`. Todo commit "de fora" leva `GIT_AUTHOR_DATE` e `GIT_COMMITTER_DATE` iguais a `MG_OLD`. Reflog apagado: remover `.git/logs/HEAD` (com `core.logAllRefUpdates=false` num repositório que já tem o arquivo o git continua gravando). 201 entradas: acrescentar linhas cruas a `.git/logs/HEAD` (`<sha> <sha> <nome> <email> <epoch> +0000<TAB>reset: moving to HEAD`), não 201 processos git. Commit do turno no meio: `git commit-tree` com data `MG_OLD` sobre o commit do turno e `git merge --ff-only <sha>`. Não editar `tests/run-tests.sh` com a suíte rodando.
  - verify: `test_related`
  - done: `bash tests/run-tests.sh guardas` passa com um caso `kit_head_sep_to` por situação das linhas de behavior (linha com duas situações dá dois casos), e a suíte de `test_related` fica verde, inclusive a checagem de bash 3.2 do grupo `estaticas`
- [x] Checkpoint wave 1: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh --changed` (suíte inteira, rodada depois da última edição de código da wave) → 1169 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado (1 MINOR: texto da decisão sobre `logs/HEAD` vazio, corrigido e registrado em Riscos)

## Wave 2 — separação no gate
Paralelo: nenhum
Base: 17b69fc5abf7267c19f5de91d44c15bdfc37317f

- [x] 2. Usar o ponto de partida na parte "commitados" da lista própria e na base do `diff_deny`
  - Evidência: `bash tests/run-tests.sh guardas` → 128 passaram, 0 falharam (24 casos `verify-gate head`, 43 `verify-gate merge` verdes); `git status --short tests/fixtures` → vazio; `bash tests/run-tests.sh --changed` (suíte inteira) → 1192 passaram, 0 falharam
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - pull em fast-forward com `db/x.sql`, sem commit do turno, regra `db/**` exige `migrations/**` → exit 0, sem `db/x.sql`
    - pull em fast-forward e depois commit do turno em `db/turno.sql` → exit 2, `disparado por: db/turno.sql`, sem o arquivo do pull
    - pull e commit do turno no mesmo arquivo, `diff_deny` com padrão que casa só a linha do pull → exit 0
    - o mesmo, com padrão que casa a linha do commit do turno → exit 2 com `<arquivo>:<linha atual>:` da linha do turno e sem a linha do pull
    - pull com linha proibida, `merge --no-ff` separável com linha proibida do outro lado e commit do turno com linha proibida, `diff_deny` → exit 2 só com `<arquivo>:<linha atual>:` do commit do turno
    - o mesmo sem o commit do turno → exit 0
    - pull em fast-forward e depois `commit --amend` do topo → exit 2 com o arquivo do commit refeito, sem `[head]`
    - commit do turno em branch nova, `switch` de volta e `merge` em fast-forward → exit 2 com o arquivo do commit
    - `switch` para branch de outra pessoa (commits de 2020 vindos do upstream) e commit do turno nela → exit 2 só com o arquivo do turno
    - commit do turno, `switch` para outra branch e volta → exit 2 com o arquivo do turno
    - `switch` para outra branch e volta sem commit → exit 0
    - pull em fast-forward e depois `git merge --no-ff` separável → exit 0, sem os arquivos do pull e sem os do outro lado
    - `git merge --no-ff` separável no turno, sem pull nem troca de branch → exit 0, sem os arquivos do outro lado e sem `[head]`
    - pull em fast-forward e merge aberto separável no mesmo turno → exit 0
    - commit do turno numa feature antiga, `switch` para a main e `merge --no-ff` dela → exit 2 com o arquivo antigo da feature e `[merge]`
    - `switch` para branch divergente e para branch sem história em comum, commits de 2020 → exit 0
    - `git stash` e `git stash pop` depois do pull, sem commit do turno → exit 0
    - commit do turno e `reset --hard` para commit de fora que não o contém → exit 0
    - commit do turno com `GIT_COMMITTER_DATE` de 2020 depois do pull → exit 2 com o arquivo dele e sem o do pull
    - commit de fora com data posterior ao instante (feito no upstream depois do prompt) → exit 2 com o arquivo dele
    - pull em fast-forward que traz `src/a.ts` e chave nova em `i18n/pt.json`, com `verify_on_stop` e `key_parity` → exit 2 pelos dois (lista inteira)
    - sem a marca desta sessão (`mg_gate outra`) depois do pull → resultado da v0.10.13
    - fast-forward de branch com commit de merge e commit direto, os dois de fora → exit 0, sem `db/direto.sql` e sem `db/so.sql`
  - action: no laço dos repositórios (`plugins/kit/scripts/verify-gate.sh:161-176`), depois de definir `co` (linha 172) e antes do `merge_committed_part` (linha 174): com marca, ler o HEAD com um `git rev-parse --verify -q HEAD`; só com HEAD diferente da marca chamar `kit_head_sep_to "$repo" "$base" "$(kit_turn_time "$repo" "$SID")" "$head"`; com `KIT_HEAD_START` preenchido, a base própria passa a ser ele, um `turn_committed` com essa base vai para um temporário próprio (`$TMPD/p-hco`) e vira o `co`; o `merge_committed_part` recebe a base própria no lugar da marca. `$TMPD/all` (linhas 169-170) não muda. Zerar `KIT_HEAD_START` e `KIT_HEAD_WHY` por repositório, como a linha 164. Gravar a base própria em `$TMPD/hb-$k` e, no `dd_collect` (linha 448), usar `$TMPD/hb-$idx` quando não vazio, senão `kit_turn_base` como hoje (índice já usado para `$TMPD/mg-$idx` na linha 449). Atualizar os comentários das linhas 60-61, 99-104, 153-156 e 420-422 (ASCII). Testes no molde de `tests/run-tests.sh:2535-2563` (coupled), `2545-2553` (`diff_deny` com número de linha) e `2443-2450` (lista inteira), com `hd_new`, `hd_up`, `mg_prompt`, `mg_gate`, `mg_check` e nomes começando por `verify-gate head`. O caso existente `verify-gate fast-forward com commit de merge e commit direto: só o direto é cobrado` (`tests/run-tests.sh:2560-2563`) muda de expectativa para exit 0 sem `db/direto.sql`, ganha nome coerente e passa a criar o merge `mx` com `GIT_AUTHOR_DATE` e `GIT_COMMITTER_DATE` iguais a `MG_OLD` (hoje ele nasce com a data atual e o resultado dependeria do segundo); nenhum outro caso existente é editado. Os casos de `diff_deny` com merge seguem o molde de `mg_ddbase` (`tests/run-tests.sh:2509-2516`).
  - verify: `test_related`
  - done: `bash tests/run-tests.sh guardas` passa com um caso `verify-gate head` por situação das linhas de behavior (linha com duas situações dá dois casos), os casos `verify-gate merge*` seguem verdes e `git status --short tests/fixtures` não mostra alteração
- [x] Checkpoint wave 2: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh --changed` (suíte inteira, depois da última edição de código da wave) → 1192 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado

## Wave 3 — linha [head]
Paralelo: nenhum
Base: 75fede9c01baa12989d3d75f2b0bdb3c1c12fa84

- [x] 3. Imprimir a linha `[head]` quando o gate bloqueia sem conseguir separar
  - Evidência: `bash tests/run-tests.sh guardas` → 141 passaram, 0 falharam (13 casos novos de `[head]`, 37 `verify-gate head` no total); `bash tests/run-tests.sh --changed` (suíte inteira) → 1205 passaram, 0 falharam
  - files: `plugins/kit/scripts/verify-gate.sh`, `tests/run-tests.sh`
  - behavior:
    - `.git/logs/HEAD` apagado, pull em fast-forward com `db/x.sql` → exit 2 com `db/x.sql` e a linha exata `[head] não foi possível separar os commits que vieram de fora em <nome do repositório>: reflog do HEAD vazio ou desligado`
    - `git pull --rebase` com commit local no turno → exit 2, `[head]`, `entrada do reflog não reconhecida (rebase)`
    - `git cherry-pick` no turno com candidato → exit 2, `[head]`, `entrada do reflog não reconhecida (cherry-pick)`
    - commit do turno abaixo de commit de fora → exit 2, `[head]`, `commit do turno no meio dos commits de fora`
    - git falso que falha em `rev-list` → exit 2, `[head]`, `erro do git ao ler o histórico`
    - mais de 200 entradas do turno no reflog → exit 2, `[head]`, `mais de 200 entradas no reflog desde o início do turno`
    - não separa e nenhuma regra é violada → exit 0, sem `[head]`
    - separa e bloqueia pelo commit do turno → exit 2, sem `[head]`
    - `stop_hook_active` verdadeiro e sem separar → exit 0, `systemMessage` com a linha `[head]`
    - pasta-mãe com `api` e `web`, os dois sem separar → uma linha `[head]` com `em api:` e outra com `em web:`
    - pasta-mãe com `api` separando e `web` não → `api` sem cobrança do pull, `web` cobrado, só a linha `em web:`
    - falha longa de `verify_on_stop` junto com `[head]` → mensagem com no máximo 10000 caracteres, com `[head]` e `cortado`
    - bloqueio com linha `[head]` → um único cabeçalho `kit verify-gate:` na mensagem
  - action: zerar `$TMPD/head-notes` junto com `merge-notes` (`plugins/kit/scripts/verify-gate.sh:159`); no laço, com `KIT_HEAD_START` vazio e `KIT_HEAD_WHY` preenchido, gravar `repositorio<TAB>motivo` como as notas de merge (`verify-gate.sh:88`). No relatório, depois do laço que monta `notes` com as linhas `[merge]` a partir de `sort -u "$TMPD/merge-notes"` (`verify-gate.sh:607-611` na v0.10.13; os números andam com a tarefa 2) e no mesmo molde (`sort -u`, `repo_name`), acrescentar a `notes` as linhas `[head]`; assim o desconto do `fit_fails` (a linha com `9000 - ${#notes}`), o `report` e o `systemMessage` valem sem mudança. Testes no molde de `tests/run-tests.sh:2452-2459` (linha exata e cabeçalho único), `2471-2482` (git falso e `systemMessage`), `2486-2489` (libera sem nota), `2491-2504` (dois repositórios) e `2597-2604` (orçamento), com nomes começando por `verify-gate head`.
  - verify: `test_related`
  - done: `bash tests/run-tests.sh guardas` passa com um caso por linha de behavior e a suíte de `test_related` fica verde
- [x] Checkpoint wave 3: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh --changed` (suíte inteira, depois da última edição de código da wave) → 1205 passaram, 0 falharam
  - Revisão: kit:code-reviewer → aprovado

## Wave 4 — docs e versão
Paralelo: nenhum
Base: 5f182058f7c57b221587e4ba9ceba1ed904c9c96

- [x] 4. Documentar o comportamento no reference e no design, com a checagem estática
  - Evidência: `bash tests/run-tests.sh --changed` (suíte inteira) → 1205 passaram, 0 falharam, com `docs: gate com merge documentado e versão do plugin no CHANGELOG` ok; prova negativa (mesmos `grep -qF` contra cópia do doc sem cada literal) → falha em cada um dos 7 literais do reference e no título do design
  - files: `docs/reference.md`, `docs/design.md`, `tests/run-tests.sh`
  - behavior:
    - `docs/reference.md` sem `[head] não foi possível separar os commits que vieram de fora` → checagem estática falha
    - `docs/reference.md` sem algum dos cinco motivos → checagem estática falha
    - `docs/reference.md` sem `Não cobre: rebase e cherry-pick no turno` na linha do `verify-gate.sh` → checagem estática falha
    - `docs/design.md` sem `**Commit que veio de fora não é mudança do turno` → checagem estática falha
  - action: em `docs/reference.md`, Checks de domínio: parágrafo novo depois do bloco de merge (linhas 101-104) com a definição de commit de fora (cadeia do primeiro pai, data anterior à marca e ausência nas entradas de criação do reflog do turno), o ponto de partida, a linha `[head]` e os cinco motivos; ajustar a definição dos alterados (linha 99), a linha do commit de merge no intervalo (linha 103: "merge trazido por pull" e "segue o diff único do início do turno ao HEAD" deixam de valer quando há ponto de partida) e a base do `diff_deny` (linha 111, "a partir do ponto de partida"). Na linha do `verify-gate.sh` (linha 344), ajustar o começo ("commitados desde o início do turno") e trocar "Não cobre: fast-forward e troca de branch no turno (...)" por "Não cobre: rebase e cherry-pick no turno (cobram tudo, com a linha `[head]`), commit feito em outro worktree com data falsificada para antes do turno (conta como de fora), commit do turno com data falsificada quando a entrada que devolve o HEAD ao commit do início do turno também tem horário falsificado"; o item antigo "rebase e cherry-pick em andamento" é fundido nesse novo (sai da lista), e o resto da linha fica como está. Em `docs/design.md`, item novo logo depois da linha 64, no formato `- **Título.** texto corrido`, com título `Commit que veio de fora não é mudança do turno; na dúvida, cobra.` e o porquê (classificar por commit e não por tipo de movimento; data e reflog juntos; lista fechada de entradas; delimitação das entradas do turno por posição porque o horário da entrada é a data do committer). Em `tests/run-tests.sh`, no bloco do grupo `estaticas` que exige `[merge] não foi possível separar` em `docs/reference.md` (`tests/run-tests.sh:2656-2665` na v0.10.13; os números andam com as tarefas 1 a 3), trocar o literal `Não cobre: fast-forward` pelos literais novos, no mesmo molde. Docs em português com acento.
  - verify: `test_related`
  - done: as checagens estáticas novas passam e falham quando o literal é removido do doc
- [x] 5. Publicar a versão 0.10.14 no CHANGELOG e no plugin.json
  - Evidência: mesma suíte → `## <versão>` ok com 0.10.14, `claude plugin validate plugins/kit` e `(marketplace)` ok; CHANGELOG sem a linha `## 0.10.14` → o `grep -qxF` da checagem não acha
  - files: `CHANGELOG.md`, `plugins/kit/.claude-plugin/plugin.json`
  - behavior:
    - `plugin.json` com `0.10.14` e `CHANGELOG.md` sem a linha `## 0.10.14` → checagem estática falha
    - `claude plugin validate` no plugin e no marketplace → aceita
  - action: `"version": "0.10.14"` em `plugins/kit/.claude-plugin/plugin.json:3`; entrada `## 0.10.14` acima de `## 0.10.13` no `CHANGELOG.md`, no formato das linhas 7-12 (`### Corrigido`, itens `- **Frase em negrito.** texto.`): o gate não cobra commit que veio de fora por fast-forward, troca de branch ou reset; a linha `[head]` quando não dá para separar. Sem citar commit, hash ou outro card.
  - verify: `test_related`
  - done: a checagem `## <versão do plugin.json>` do grupo `estaticas` passa com `0.10.14` e o `claude plugin validate` aceita
- [x] Checkpoint wave 4: re-rodar os verify da wave, confirmar cada done, revisar o diff da wave, avaliar o contexto
  - Evidência: `bash tests/run-tests.sh --changed` (suíte inteira, depois das tarefas 4 e 5) → 1205 passaram, 0 falharam; depois da revisão, só texto do reference mudou, com os literais da checagem intactos (`grep -qF 'Não cobre: rebase e cherry-pick no turno' docs/reference.md` → ok)
  - Revisão: kit:code-reviewer → aprovado (2 MINOR de texto no reference, corrigidos)

## Wave final — revisão e verificação
- [x] F1. Revisão independente: `kit:code-reviewer` e `kit:security-reviewer` sobre todos os arquivos alterados
  - Evidência: diff `1f49af2..fde236b` → kit:code-reviewer aprovado (1 MINOR: entrada do reflog com assunto vazio vira `(?)`, fora da definição de `<ação>`); kit:security-reviewer aprovado (1 MINOR: `KIT_HEAD_START` sem checagem de hexadecimal antes de virar argumento do git; hoje só vem do `rev-list`)
- [x] F2. Corrigir BLOCKER e MAJOR e repetir a revisão, no máximo 3 rodadas por revisor; se sobrar algum, perguntar ao usuário
  - Evidência: nenhum BLOCKER ou MAJOR; os 2 MINOR ficam anotados
- [x] F3. Verificação ponta a ponta da SPEC: `bash tests/run-tests.sh guardas` verde, com os três casos do lado perigoso (commit do turno depois de pull, commit do turno em outra branch trazido por fast-forward, `switch` e volta) entre os que passam; `git status --short tests/fixtures` vazio e casos `verify-gate merge*` verdes; `bash tests/run-tests.sh` (suíte inteira, em segundo plano) verde, com o `claude plugin validate` do grupo `estaticas` aceitando a `0.10.14`
  - Evidência: `bash tests/run-tests.sh` (suíte inteira, sem filtro, inclui o grupo `guardas`) → 1205 passaram, 0 falharam; os três do lado perigoso ok (`verify-gate head: commit do turno depois do pull é cobrado sem o arquivo do pull`, `... em branch nova trazido por fast-forward é cobrado`, `... switch e volta continua cobrado`); 43 casos `verify-gate merge` ok; `git status --short tests/fixtures` vazio; `claude plugin validate plugins/kit` e `(marketplace)` ok com 0.10.14

## Decisões
- 2026-12-04 · kit · Entradas do turno no reflog delimitadas pela posição: da mais nova para a mais antiga, param na primeira que aponta para a marca com horário menor ou igual ao instante; o que está acima é do turno, qualquer que seja o horário — o horário da entrada é a data do committer, e o filtro só por horário da SPEC deixava o commit do turno com data falsificada passar como de fora; decisão registrada também na SPEC.md.
- 2026-12-04 · kit · Parada com horário menor ou igual (e não só menor) — entrada anterior ao turno no mesmo segundo do prompt não arrasta para dentro do turno os commits antigos criados no mesmo repositório; o custo é perder entrada do turno abaixo de um retorno à marca no mesmo segundo do prompt, que só importa com data falsificada.
- 2026-12-04 · kit · `<ação>` é `rebase` quando o trecho antes do primeiro `:` tem a palavra `rebase`, `--rebase`, `-r` ou uma que começa por `--rebase=`; senão a primeira palavra em minúsculas, só letras e `-` — as entradas de `git pull --rebase` começam por `pull`, e o caso de borda da SPEC pede `(rebase)`; registrada também na SPEC.md.
- 2026-12-04 · kit · Entrada com uma dessas palavras nunca é reconhecida, nem `pull --rebase: Fast-forward` — a SPEC põe `git pull --rebase` fora de escopo cobrando tudo (decisão do usuário de 2026-12-02), e a lista de movimento não abre exceção; `pull` ou `merge` só é movimento ou criação sem `(` antes do sufixo, para o assunto de um `(pick)` não casar.
- 2026-12-04 · kit · Cadeia lida com `git rev-list --first-parent --timestamp <HEAD> ^<marca>`, sem teto e sem motivo novo — com a marca fora da história do HEAD o git devolve a cadeia até o ancestral comum ou a raiz com exit 0, e o custo é um processo; a lista de motivos da SPEC fica fechada em cinco.
- 2026-12-04 · kit · Marca presente com instante vazio (falha de `date -r` e de `stat -f`): silêncio, comportamento da v0.10.13 — sem instante não há candidato a classificar e a SPEC não prevê motivo para isso.
- 2026-12-04 · kit · Nomes: `kit_head_sep_to`, `KIT_HEAD_START`, `KIT_HEAD_WHY`, `$TMPD/hb-<k>`, `$TMPD/head-notes`, helpers `hd_new`, `hd_up`, `hd_lib` — no padrão de `kit_merge_sep_to`, `mg-<k>`, `merge-notes` e `mg_*`.
- 2026-12-04 · kit · O gate lê o HEAD com um `rev-parse` por repositório com marca e só calcula `kit_turn_time` e chama a função com HEAD diferente da marca — turno comum paga um processo git a mais, não quatro.
- 2026-12-04 · kit · Linhas `[head]` vêm depois das `[merge]` no relatório — mesma variável `notes`, então orçamento e `systemMessage` valem sem código novo.
- 2026-12-04 · kit · O caso existente `verify-gate fast-forward com commit de merge e commit direto` passa a esperar exit 0 — o commit direto de 2020 trazido por fast-forward é exatamente o commit de fora desta SPEC; o nome não começa por `verify-gate merge`, então o item 2 da verificação da SPEC continua valendo.
- 2026-12-04 · kit · A checagem estática `Não cobre: fast-forward` é trocada pelos literais do comportamento novo — o trecho que ela exige é o que a SPEC manda reescrever.
- 2026-12-04 · kit · Testes de reflog apagado e de mais de 200 entradas mexem direto em `.git/logs/HEAD` — `core.logAllRefUpdates=false` não para de gravar em repositório que já tem o arquivo, e 201 comandos git custariam segundos no Windows.
- 2026-12-04 · kit · Versão `0.10.14` — próxima patch depois da `0.10.13`.
- 2026-12-04 · kit · Antes do `git log -g`, `kit_head_sep_to` roda `git reflog exists HEAD` (1 → `reflog do HEAD vazio ou desligado`; outro status → `erro do git ao ler o histórico`) — sem `logs/HEAD` o `git log -g HEAD` do git 2.49 lê o reflog da branch, que não tem as trocas de branch, e a saída nunca vinha vazia; custa um processo só quando há candidato. Muda a seção Interfaces (comando a mais).
- 2026-12-04 · kit · `<ação>` em minúsculas com `tolower` do awk, que já classifica as entradas — mesmo resultado do `tr`, sem processo a mais; nunca `${x,,}`.
- 2026-12-04 · kit · Testes que criam branch antes do instante não usam data falsa nas trocas de branch — com `GIT_COMMITTER_DATE` de 2020 o `checkout` também grava a entrada com horário de 2020.
- 2026-12-04 · kit · `verify` de todas as tarefas é `test_related`; o `kit.json` não tem `build`, `lint`, `typecheck` nem `smoke`, e o passo F4 foi removido — com `lib.sh` ou `tests/run-tests.sh` alterados, `--changed` roda a suíte inteira, como o CLAUDE.md pede para mudança de script.

## Riscos
- `logs/HEAD` existente e vazio: `git reflog exists HEAD` devolve 0 e o `git log -g HEAD` lê o reflog da branch, sem as trocas de branch — sem a entrada da marca, a leitura cai em `branch: Created ...` e não separa (motivo `entrada do reflog não reconhecida (branch)`); só separaria errado com commit do turno de data falsificada feito em outra branch.
- Horário da entrada do reflog igual à data do committer foi observado só no git 2.49 do Windows — os casos da tarefa 1 com `GIT_COMMITTER_DATE` de 2020 falham no CI (macOS) se outra versão se comportar diferente; nesse caso a regra de parada continua segura (cobra mais), e o teste diz qual caso mudou.
- Casos existentes com commit de data atual criado antes do `mg_prompt` mudam de caminho conforme o segundo (mesmo segundo: do turno pela data; segundo anterior: de fora) — conferidos pela leitura: `tests/run-tests.sh:2556-2559` dá exit 0 nos dois caminhos, e o de `2560-2563` deixa de depender do segundo com a data fixa que a tarefa 2 põe no merge `mx`.
- `mg_fakegit <status> log` e `rev-list` derrubam também as chamadas existentes (`lib.sh:1063`, `verify-gate.sh:108` e `:136`) — usar esses casos só em cenário sem merge, onde essas chamadas não mudam o resultado.
- `%gs` traz o assunto do commit (`commit: x: Fast-forward`) e argumentos do `pull` com `:` de URL — a classificação ancora no prefixo antes de olhar o sufixo; a tarefa 1 leva um caso com assunto terminado em `: Fast-forward`.
- `git pull` com `pull.rebase=true` que termina em fast-forward grava `pull: Fast-forward`, igual ao pull comum — conta como movimento, porque o reflog não distingue e nenhum commit foi reescrito; quando o rebase roda, as entradas `pull (start)` cobram tudo com `(pull)`.
- A detecção de rebase olha só o trecho antes do primeiro `:`: remoto com `:` antes da opção (`pull git@host:r --rebase: Fast-forward`), opções curtas combinadas (`pull -vr: Fast-forward`) e opção abreviada (`pull --reb: Fast-forward`) caem em movimento quando terminam em fast-forward — mesmo efeito do `pull.rebase=true`: nenhum commit reescrito; quando o rebase roda, as entradas `(start)` cobram tudo.
- Custo por Stop: um `rev-parse` a mais por repositório com marca; com HEAD movido, `kit_turn_time` (3 processos git e um `date`) e o `rev-list`; com candidato, mais o `git log -g` e um `git diff --name-only` — só nos turnos em que o HEAD andou.
- Editar `tests/run-tests.sh` com a suíte rodando quebra a execução — nenhuma wave tem tarefas em paralelo (a 4 edita o arquivo e a 5 rodaria a suíte ao mesmo tempo), e a suíte roda só depois da última edição da tarefa.
- Teste de tempo (`em ate 30s`) e `fork: Resource temporarily unavailable` falham por carga no Windows — rodar o grupo sozinho antes de tratar como regressão.
- O `advise.sh` continua medindo contra a marca (`kit_turn_base`) e pode citar linha de commit de fora que o gate já não cobra — fora do escopo da SPEC; é só aviso.
