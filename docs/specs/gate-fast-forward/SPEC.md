# Gate com fast-forward e troca de branch no turno

## Objetivo
Hoje o `verify-gate.sh` soma aos alterados os commitados no turno com `git diff --name-only <marca do turno> HEAD`. Quando o HEAD anda dentro do turno sem commit do turno (`git pull` ou `git merge` em fast-forward, `git switch`/`checkout` para outra branch, `git reset` para outro commit), esse intervalo traz o trabalho de outras pessoas, e `coupled_changes` e `diff_deny` bloqueiam o fim de turno por mudança que não é do turno. O resultado esperado, para quem usa o kit: o gate cobra só os commits feitos no turno, e na dúvida continua cobrando tudo, como hoje.

## Escopo
- "Hoje" nesta SPEC é o comportamento da v0.10.13: a parte "commitados" da lista própria vem de `merge_committed_part` com base na marca (merges separáveis do turno tirados) ou, sem merge separável, de `turn_committed`.
- Só a cadeia do primeiro pai é olhada: `git rev-list --first-parent HEAD ^<marca>`. Commits que só aparecem pelo segundo pai de um merge são o outro lado desse merge e ficam com a separação do item do merge.
- Commit "de fora": está nessa cadeia, tem data de commit (`%ct`) anterior ao instante da marca (`kit_turn_time`) e não foi criado por uma entrada de criação do reflog do HEAD neste turno. Os demais commits da cadeia são "do turno".
- Sem candidato a commit de fora na cadeia (nenhum commit com data anterior à marca), ou com candidatos que o reflog mostra terem sido todos criados no turno, o gate faz exatamente o que faz hoje, em silêncio.
- Com commits de fora e os commits do turno todos no topo da cadeia (do HEAD para trás, só commits do turno, merges do turno incluídos, até o primeiro commit de fora, chamado aqui de "ponto de partida"), e nenhum commit do turno abaixo do ponto de partida:
  - a parte "commitados" da lista usada por `coupled_changes` e `diff_deny` é a de hoje calculada com o ponto de partida no lugar da marca (`merge_committed_part` e `turn_committed` com base no ponto de partida), de modo que merges do turno acima dele continuam separados como na v0.10.13;
  - o `diff_deny` mede as linhas adicionadas a partir do ponto de partida, e não da marca, e só tira as linhas dos merges separáveis acima dele;
  - sem nenhum commit do turno, o ponto de partida é o próprio HEAD: a parte "commitados" fica vazia e só o working tree é cobrado.
- `verify_on_stop` e `key_parity` continuam vendo a lista inteira (marca até HEAD, mais working tree e não rastreados), como no item do merge.
- Quando há candidato a commit de fora mas não dá para separar, o gate cobra como hoje e, só se bloquear, acrescenta depois das falhas uma linha por repositório e motivo: `[head] não foi possível separar os commits que vieram de fora em <repositório>: <motivo>`. Motivos, texto fixo:
  - `reflog do HEAD vazio ou desligado`
  - `entrada do reflog não reconhecida (<ação>)`, com `<ação>` sendo a primeira palavra da entrada, só letras minúsculas e `-` (ex.: `rebase`, `cherry-pick`)
  - `mais de 200 entradas no reflog desde o início do turno`
  - `commit do turno no meio dos commits de fora`
  - `erro do git ao ler o histórico`
- Merge aberto (`MERGE_HEAD`) no mesmo turno continua separado pela lógica do item do merge; a parte "commitados" é a desta SPEC.

## Fora de escopo
- Rebase e cherry-pick no turno (inclusive `git pull --rebase`): a entrada do reflog não é reconhecida, cobra tudo com a linha `[head]`.
- Commit feito em outro worktree com data falsificada para antes do turno: conta como de fora (registrado em "Não cobre" do reference).
- Mudar a marca do turno (`kit-turn-head`), o carimbo `kit-verify-*`, `verify_on_stop` e `key_parity`.

## Decisões
- 2026-12-02 · usuário · Classificar por commit, não por tipo de movimento do HEAD — o tipo de movimento não diz de quem é o commit (fast-forward de uma branch criada no turno traz commits do turno).
- 2026-12-02 · usuário · Commit só é de fora com as duas condições: data anterior à marca e ausente das entradas de criação do reflog do turno — a data cobre commit feito em outro worktree ou branch; o reflog cobre commit do turno com data falsificada.
- 2026-12-02 · usuário · Rebase e cherry-pick fora de escopo, cobram tudo — escopo menor; pode virar item próprio.
- 2026-12-02 · usuário · Aviso `[head]` só quando bloqueia, no mesmo formato do `[merge]` — sem ruído quando passa; quem lê a falha entende por que um arquivo alheio foi cobrado.
- 2026-12-02 · kit · Entradas reconhecidas do reflog (testadas no git 2.49): de criação, `commit:`, `commit (amend):`, `commit (initial):`, `commit (merge):`, `revert:` e `<pull|merge ...>: Merge made by ...`; de movimento, `checkout: moving from ...`, `reset: moving to ...` e `<pull|merge ...>: Fast-forward`. Qualquer outra entrada desde a marca cobra tudo — lista fechada é o lado seguro.
- 2026-12-04 · kit · Entradas do reflog do turno são delimitadas pela posição, não só pelo horário: lidas da mais nova para a mais antiga, até 200, param na primeira que aponta para o commit da marca com horário igual ou anterior ao instante da marca (o HEAD como estava no início do turno); toda entrada acima dela é do turno, qualquer que seja o horário — o horário da entrada é a data do committer (`GIT_COMMITTER_DATE`), então o filtro só por horário (decisão de 2026-12-02, substituída por esta) pulava a entrada do commit com data falsificada e contrariava a decisão das duas condições; o teto continua limitando o custo por Stop.
- 2026-12-04 · kit · `<ação>` da entrada não reconhecida: `rebase` quando o trecho antes do primeiro `:` tem a palavra `rebase`, `--rebase`, `-r` ou uma que começa por `--rebase=` (ex.: `pull --rebase (start): ...`); senão a primeira palavra em minúsculas, só letras e `-`. Entrada com uma dessas palavras nunca é reconhecida, nem `pull --rebase: Fast-forward` — a primeira palavra das entradas de `git pull --rebase` é `pull`, o caso de borda pede `(rebase)`, e `git pull --rebase` está fora de escopo cobrando tudo.
- 2026-12-02 · kit · Candidatos a commit de fora são calculados só pela data, antes de ler o reflog — sem candidato, nada muda e nenhuma linha `[head]` aparece, então turnos comuns não pagam a leitura do reflog.
- 2026-12-02 · kit · Commit de outra pessoa com data igual ou posterior à marca (empurrado durante o turno e puxado) conta como do turno — erra para o lado de cobrar.
- 2026-12-02 · kit · Commits de fora que são merges (histórico do upstream) são só commits de fora.
- 2026-12-02 · usuário · Olhar só a cadeia do primeiro pai e reaproveitar a separação da v0.10.13 a partir do ponto de partida — classificar o lado de um merge do turno como "de fora" faria todo merge separável cair em "cobra tudo" (regressão da v0.10.13); alternativa descartada: merge do turno com commits de fora cobrar tudo.
- 2026-12-02 · kit · Sem separação (linha `[head]`), vale o comportamento da v0.10.13 com base na marca, não o diff único da marca ao HEAD — a separação de merge já entregue não depende desta.

## Arquivos e interfaces envolvidos
- `plugins/kit/scripts/verify-gate.sh` — a parte "commitados" da lista própria (`$TMPD/own`) e a base do `diff_deny` por repositório passam a vir da separação; linha `[head]` no relatório, com o tamanho descontado do orçamento do `fit_fails`, como a `[merge]`.
- `plugins/kit/scripts/lib.sh` — função nova que, dado repositório, marca, instante e HEAD, devolve o ponto de partida ou o motivo de não separar (no molde de `kit_merge_sep_to`, com globais de resultado e de motivo).
- `tests/run-tests.sh` — casos novos no grupo `guardas`, no molde dos casos `verify-gate merge*`.
- `docs/reference.md` — comportamento em Checks de domínio e na linha do verify-gate ("Não cobre").
- `docs/design.md` — decisão nova ao lado de "Merge não é mudança do turno; na dúvida, cobra."
- `CHANGELOG.md` e `plugins/kit/.claude-plugin/plugin.json` — próxima versão patch.

## Casos de borda
- Sem marca do turno desta sessão → como hoje.
- HEAD igual à marca, ou intervalo `HEAD ^<marca>` vazio (reset para trás, amend sem nada de fora) → como hoje.
- `git pull` em fast-forward e nenhum commit do turno, com um arquivo do pull casando `when` de `coupled_changes` → libera.
- `git pull` em fast-forward, depois commit do turno tocando arquivo que casa `when` → bloqueia (o commit do turno continua cobrado).
- Pull e commit do turno no mesmo arquivo, `diff_deny` com padrão que casa só a linha do pull → libera; padrão que casa a linha do commit do turno → bloqueia.
- Commit do turno numa branch nova, `switch` de volta e `merge` em fast-forward dessa branch → os commits são do turno, cobrados como hoje.
- `switch` para branch de outra pessoa, commit do turno nela → só o commit do turno é cobrado.
- `switch` para outra branch e volta sem commit → como hoje (intervalo vazio).
- `git pull` em fast-forward e depois `git merge --no-ff` de outra branch no mesmo turno → o ponto de partida é o topo do pull; o merge é separado como na v0.10.13 e os commits do pull não são cobrados.
- `git merge --no-ff` separável no turno sem nenhum movimento de HEAD alheio → igual à v0.10.13 (o outro lado está fora da cadeia do primeiro pai).
- Commit do turno numa feature antiga, `switch` para a main e `merge --no-ff` dessa feature → o merge não é separável (o outro lado tem commit do turno) e os commits da feature anteriores ao turno também são cobrados: erra para o lado de cobrar.
- `switch` para branch distante: o tamanho da cadeia do primeiro pai e o comportamento de `--first-parent HEAD ^<marca>` com a marca fora da história do HEAD ficam para o plano decidir (teto e motivo, se precisar).
- `git stash` e `git stash pop` no turno (entrada `reset: moving to HEAD`) com candidato a commit de fora → separação continua.
- Commit do turno, depois `reset` para um commit de fora que não contém o commit do turno → o commit do turno não está mais no HEAD; a parte "commitados" fica vazia (o que foi descartado não é cobrado).
- Commit do turno com `GIT_COMMITTER_DATE` anterior à marca → continua do turno pelo reflog.
- Commit de fora com data posterior à marca → cobrado.
- `core.logAllRefUpdates=false` ou reflog apagado, com candidato a commit de fora → cobra tudo e, se bloquear, linha `[head]` com `reflog do HEAD vazio ou desligado`.
- `git pull --rebase` ou `cherry-pick` no turno com candidato a commit de fora → cobra tudo, linha `[head]` com `entrada do reflog não reconhecida (rebase)` ou `(cherry-pick)`.
- Commit do turno entre commits de fora na cadeia do primeiro pai → cobra tudo, motivo `commit do turno no meio dos commits de fora`.
- Falha de qualquer comando git na separação (git falso no PATH) → cobra tudo, motivo `erro do git ao ler o histórico`.
- Vários repositórios: cada um separado por conta própria; a linha `[head]` cita o repositório pelo nome relativo à pasta da sessão.
- Gate que passa → nenhuma linha `[head]`.

## Verificação ponta a ponta
1. Casos novos no grupo `guardas` de `tests/run-tests.sh`, com repositório e upstream reais criados no teste e datas fixas de commit, cobrindo cada caso de borda acima. Os três do lado perigoso são critério de aceite: commit do turno depois de pull continua cobrado; commit do turno em outra branch trazido por fast-forward continua cobrado; `switch` e volta não esconde commit do turno. `bash tests/run-tests.sh guardas` verde.
2. As fixtures de `tests/fixtures/verify-gate.json` passam sem edição, e os casos `verify-gate merge*` da v0.10.13 continuam verdes.
3. `bash tests/run-tests.sh` (suíte inteira) verde e `claude plugin validate` aceitando a versão nova.
