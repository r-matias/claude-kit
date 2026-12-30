# Gate de fim de turno com merge

## Objetivo
Hoje o `verify-gate.sh` trata como "alterado no turno" tudo o que difere do HEAD, mais o que foi commitado desde o início do turno. Com um merge aberto (MERGE_HEAD presente), ou com um commit de merge nesse intervalo, a lista traz todos os arquivos que vieram do outro lado, e uma regra `coupled_changes` ou `diff_deny` de nível `block` barra o fim de turno por mudança que o turno não escreveu. Caso real: o merge do repositório de origem trouxe o `schema.sql`, e a regra "schema.sql exige migração" barrou o turno.

Resultado esperado, para quem roda merge num projeto com checks de domínio: o gate cobra `coupled_changes` e `diff_deny` só sobre o que o turno escreveu (resolução de conflito, edição manual e commits do turno). Na dúvida sobre o que veio do merge, cobra tudo como hoje: o trabalho do turno nunca é liberado por causa do merge.

## Escopo
Termos usados abaixo:
- **Início do turno:** o commit gravado pela sessão na marca `kit-turn-head` e o instante em que essa marca foi gravada.
- **Outro lado** de um merge de pais P1 e P2: os commits alcançáveis de P2 e não de P1. No merge aberto, P1 é o HEAD e P2 é o MERGE_HEAD.
- **Resultado automático:** a árvore devolvida por `git merge-tree --write-tree --allow-unrelated-histories P1 P2`. Status 0 (sem conflito) e status 1 (com conflito, árvore gravada com os marcadores) valem; status maior que 1 ou saída sem árvore é erro.
- **Merge separável:** merge de dois pais em que as três condições valem: o resultado automático foi calculado sem erro; a marca do início do turno desta sessão existe; nenhum commit do outro lado tem data do commit (committer date, `%ct`) igual ou posterior ao instante do início do turno. A data do autor (`%at`) não é usada.
- **Intervalo:** os commits de `git rev-list --first-parent <início do turno>..HEAD`, quando o início do turno é ancestral do HEAD.

A lista de alterados de hoje tem três partes: diff da árvore de trabalho contra o HEAD, não rastreados e commitados desde o início do turno (um diff único do início do turno ao HEAD). O que muda, só para `coupled_changes` e `diff_deny`:

- Merge aberto separável, lista: a parte "árvore de trabalho contra o HEAD" passa a ser "árvore de trabalho contra o resultado automático". Arquivo cujo conteúdo na árvore de trabalho é igual ao do resultado automático não entra por essa parte. Caminho ainda não mesclado no índice (`git ls-files -u`) entra sempre, sem depender da comparação. Não rastreados e commitados desde o início do turno continuam entrando.
- Merge aberto separável, `diff_deny`: as linhas adicionadas na árvore de trabalho são as que diferem do resultado automático. Linha que veio do outro lado não conta, nem dentro de arquivo com conflito resolvido. Linha de commit normal do turno, feito antes de abrir o merge, continua contando. O número citado é o da linha no arquivo atual.
- Merge separável no intervalo: com pelo menos um, a parte "commitados desde o início do turno" deixa de ser um diff único e passa a ser a união, commit a commit do intervalo: commit de merge separável contribui só com os arquivos em que difere do resultado automático dos seus dois pais, e no `diff_deny` só com as linhas dessa diferença; qualquer outro commit do intervalo (normal ou merge não separável) contribui com o diff contra o primeiro pai. Vale para merge criado no turno e para merge trazido por pull ou troca de branch. O `diff_deny` continua citando o número da linha no arquivo atual, e linha que não está mais no arquivo atual não conta, como hoje; como montar isso é do plano.
- Merge não separável (aberto ou no intervalo): o gate cobra tudo desse merge, como hoje, e a mensagem de bloqueio ganha, por repositório, uma linha para cada motivo distinto: `[merge] não foi possível separar o que veio do merge em <repositório>: <motivo>`. Motivos: git sem `merge-tree --write-tree` (anterior ao 2.38), merge com mais de dois pais, erro do `git merge-tree`, outro lado com commit feito neste turno, sem a marca do início do turno. A linha só aparece quando o gate bloqueia (exit 2 ou `systemMessage`).
- Teto: com mais de 20 commits de merge no intervalo de um repositório, nenhum deles é separado; a parte "commitados" volta a ser o diff único de hoje, com a linha `[merge]` e o motivo "mais de 20 merges desde o início do turno". O merge aberto continua tratado.
- `verify_on_stop` e `key_parity` não mudam: continuam usando a lista inteira de hoje, com o que veio do merge.
- Sem merge aberto e sem commit de merge no intervalo, o comportamento é idêntico ao de hoje, inclusive o diff único do início do turno ao HEAD.

## Fora de escopo
- Fast-forward (`git pull` ou `git merge` sem commit de merge) e troca de branch dentro do turno: o HEAD anda sem commit do turno, e os commits diretos que vieram junto continuam cobrados como hoje. Só o que entrou por commit de merge separável do intervalo sai, pela regra do Escopo. Fica documentado como limite conhecido em `docs/reference.md` e já está registrado como item 5 da seção "Pendente" do `Aditivo — Roteiro de implementação.md` (raiz, fora do git).
- Início do turno que não é ancestral do HEAD (troca para branch divergente, `pull --rebase`, `reset`): não há intervalo; a parte "commitados" segue o diff único de hoje, sem separar merge nenhum e sem a linha `[merge]`. O merge aberto continua tratado.
- Rebase e cherry-pick em andamento (REBASE_HEAD, CHERRY_PICK_HEAD): comportamento de hoje.
- `git merge --squash` (sem MERGE_HEAD e sem commit de merge) e merge com opção de estratégia ou driver de merge (`-X ours`, `-X theirs`), em que o resultado real difere do `git merge-tree` padrão: o gate cobra o que diferir, como edição manual. Entra na mesma linha de limite conhecido de `docs/reference.md`.
- Separar, num merge cujo outro lado tem commit do turno, o que é do turno do que não é: esse merge é cobrado inteiro.
- `advise.sh` (avisos `warn` na edição): continua contando as linhas contra o início do turno, inclusive durante um merge.
- O carimbo `kit-verify-*`, o `.claude/kit-skip`, a passada com `stop_hook_active` e o adiamento por subagent: sem mudança.
- Chave nova no `kit.json`: não há; o tratamento vale sempre.

## Decisões
- 2026-12-01 · usuário · com merge aberto, cobrar só o editado à mão, medido contra o resultado automático do merge — alternativa descartada: rebaixar `coupled_changes` e `diff_deny` a aviso enquanto o merge estiver aberto (deixaria passar edição manual feita durante o merge).
- 2026-12-01 · usuário · sem `git merge-tree --write-tree` (git < 2.38), o gate cobra tudo como hoje e diz na mensagem que não conseguiu separar o que veio do merge; nunca libera por falta da ferramenta.
- 2026-12-01 · usuário · arquivo resolvido pelo rerere conta como conflito resolvido e continua cobrado.
- 2026-12-01 · usuário · merge commitado dentro do turno recebe o mesmo tratamento do merge aberto.
- 2026-12-01 · usuário · o tratamento vale para qualquer commit de merge do intervalo, criado no turno ou trazido por pull — alternativa descartada: só merge criado no turno, que exigiria ler o reflog (mecanismo do item 5 do roteiro).
- 2026-12-01 · usuário · merge cujo outro lado tem commit feito durante o turno não é separado: o gate cobra tudo desse merge e avisa na mensagem — alternativas descartadas: cobrar só os commits do turno do outro lado (lista e linhas montadas commit a commit, spec e plano maiores) e aceitar como limite (trabalho commitado em outra branch e mesclado no mesmo turno deixaria de ser cobrado, regressão). Custo aceito: no fluxo "commita na branch e mescla na main no mesmo turno" o falso bloqueio de hoje continua, e um repositório de origem que recebeu commit durante um turno longo cai na mesma regra.
- 2026-12-01 · usuário · fast-forward e troca de branch no turno ficam fora e viram item no roteiro.
- 2026-12-01 · usuário · rebase e cherry-pick em andamento ficam fora de escopo.
- 2026-12-01 · usuário · a data comparada com o início do turno é a do commit (committer date, `%ct`), não a do autor (`%at`) — rebase, cherry-pick e `--amend` feitos no turno mantêm a data antiga do autor e atualizam a do commit; pela data do autor esses commits pareceriam anteriores ao turno e o merge seria separado por engano.
- 2026-12-01 · kit · commit do turno é reconhecido pela data do commit igual ou posterior ao instante da marca do início do turno — a marca atual guarda só o HEAD inicial e não enxerga commit feito em outra branch; a data erra para o lado de cobrar (commit de outra pessoa feito durante o turno conta como do turno).
- 2026-12-01 · kit · sem a marca do início do turno desta sessão, o merge não é separado — sem ela não há como saber se o outro lado tem commit do turno, e a regra do usuário é cobrar tudo na dúvida.
- 2026-12-01 · kit · merge com mais de dois pais e erro do `git merge-tree` caem na mesma regra do git antigo — o `merge-tree --write-tree` aceita só dois lados.
- 2026-12-01 · kit · o `git merge-tree` roda com `--allow-unrelated-histories` — sem a opção, merge de históricos sem ancestral comum (repositório derivado por cópia, não por fork) daria erro e nunca seria separado; com histórico comum a opção não muda nada.
- 2026-12-01 · kit · "cobra tudo" vale por merge, não pelo repositório inteiro: um merge não separável no intervalo não impede separar os outros.
- 2026-12-01 · kit · teto de 20 commits de merge por repositório no intervalo — cada um custa um `git merge-tree` a cada Stop, e criar processo no Windows é caro; acima do teto vale o comportamento de hoje, com a linha na mensagem.
- 2026-12-01 · kit · com merge separável no intervalo, a parte "commitados" vira união commit a commit, e um arquivo alterado e desfeito em commits do turno pode continuar na lista — erra para o lado de cobrar; sem merge no intervalo o diff único de hoje é mantido para não mudar nenhum caso existente.
- 2026-12-01 · kit · `key_parity` continua com a lista inteira — confere o estado final dos arquivos pareados, como build e teste; um merge que deixa chaves divergentes quebrou o projeto, não importa quem escreveu a linha.
- 2026-12-01 · kit · conflito ainda não resolvido continua cobrado pelo índice (`git ls-files -u`), não pela comparação de conteúdo — o rótulo do marcador do `merge-tree` pode coincidir com o do merge real (num `git pull` o outro lado é citado pelo hash), e um turno que termina com conflito aberto deve ser barrado pelas regras que casam o arquivo.
- 2026-12-01 · kit · o `git merge-tree --write-tree` grava árvores e blobs soltos no `.git` do usuário a cada Stop com merge (até 20 por repositório, pelo teto) — inofensivo, o `git gc` limpa; fica registrado na decisão de `docs/design.md` por ser escrita nova do gate no repositório.
- 2026-12-01 · kit · os casos de teste ficam em `tests/run-tests.sh`, no grupo `guardas` (`g_guardas`), que já cobre commit dentro do turno, e não em `tests/fixtures/verify-gate.json` — as fixtures não montam histórico com dois lados; os casos com commit no turno já são roteirizados nesse arquivo.
- 2026-12-01 · kit · `advise.sh` fica fora — rodaria um `git merge-tree` a cada edição durante o merge, para um aviso que não bloqueia.

Medido em 2026-12-01 num repositório de rascunho (git 2.49), com três arquivos no outro lado (um só de lá, um mesclado dos dois lados sem conflito, um com conflito): `git diff --name-only HEAD` lista os três; `git diff --name-only <árvore do merge-tree>` lista só o do conflito; depois de resolver o conflito e editar um quarto arquivo à mão, lista os dois, e as linhas adicionadas contra essa árvore são só a da resolução e a da edição. Com o merge commitado, `git diff --name-only <início do turno> HEAD` volta a listar os três, e a comparação do commit com o `merge-tree` dos dois pais lista só o do conflito.

## Arquivos e interfaces envolvidos
- `plugins/kit/scripts/verify-gate.sh` — segunda lista de alterados, sem o que veio de merge separável, usada por `run_coupled` e `run_diff_deny` (`dd_collect`); `run_verify` e `run_key_parity` seguem com a lista inteira; linha `[merge]` na mensagem de bloqueio.
- `plugins/kit/scripts/lib.sh` — funções novas: resultado automático de um merge (vazio quando não dá para calcular, com o motivo), instante da marca do início do turno, teste de merge separável e linhas adicionadas com merge. `kit_turn_mark`, `kit_turn_base` e `kit_added_lines` mantêm assinatura e resultado para o `advise.sh`.
- `tests/run-tests.sh` — casos roteirizados novos no grupo `guardas` (`g_guardas`), junto dos casos do `verify-gate` com commit no turno.
- `docs/reference.md` — "Checks de domínio" (o que conta como alterado e como linha adicionada com merge) e a linha do `verify-gate.sh` na tabela de hooks, com a linha `[merge]` e o limite conhecido (fast-forward, troca de branch, rebase, cherry-pick, squash, opção de estratégia, commit do turno no outro lado).
- `docs/design.md` — decisão "merge não é mudança do turno; na dúvida, cobra", com a nota de que o `git merge-tree --write-tree` grava objetos soltos no `.git`.
- `CHANGELOG.md` e `plugins/kit/.claude-plugin/plugin.json` — versão 0.10.13.
- Contrato do hook: entrada e saída do Stop não mudam (exit 2 com mensagem única no stderr; `systemMessage` na passada com `stop_hook_active`). Nenhuma chave nova no `kit.json`.

## Casos de borda
- Arquivo só do outro lado, sem edição no turno, casando `when` de regra `block` → sai da lista; o gate libera.
- Arquivo mesclado dos dois lados sem conflito e sem edição no turno → sai da lista.
- Arquivo com conflito resolvido à mão casando `when` → continua na lista; a regra bloqueia se nenhum `require` foi escrito no turno.
- Arquivo resolvido pelo rerere → continua na lista, como conflito resolvido.
- Conflito ainda não resolvido (caminho não mesclado no índice) → continua na lista, mesmo que o conteúdo com marcadores coincida com o do resultado automático.
- Conflito sem marcador (modificado de um lado e apagado do outro, renomeação) resolvido deixando o arquivo igual ao resultado automático → vale a regra geral: sai da lista.
- Arquivo do merge editado à mão depois (sem conflito) → continua na lista; no `diff_deny` contam só as linhas da edição.
- `require` satisfeito só por arquivo que veio do merge → não satisfaz: a regra bloqueia se o `when` foi disparado por arquivo escrito no turno (hoje passaria).
- Linha com padrão proibido que veio do outro lado, em arquivo com conflito resolvido → não aparece no `diff_deny`; linha proibida escrita na resolução → aparece com `arquivo:linha` do arquivo atual.
- Arquivo não rastreado criado no turno durante o merge → conta inteiro, como hoje.
- Commit normal feito no turno antes de abrir o merge → arquivos e linhas desse commit continuam cobrados, mesmo com o arquivo igual ao resultado automático do merge.
- Turno commita numa branch e faz merge dela (aberto ou commitado) no mesmo turno → merge não separável: cobra tudo desse merge, com a linha `[merge]` e o motivo "outro lado com commit feito neste turno".
- Commit antigo de uma branch refeito no turno com `--amend`, cherry-pick ou rebase (data do autor anterior ao turno, data do commit dentro dele), depois merge dessa branch → conta como commit feito neste turno: merge não separável, com a linha `[merge]`.
- Gate sem a marca do início do turno desta sessão (marca ausente ou de outra sessão) com merge aberto → não separa: cobra tudo, com a linha `[merge]`.
- Pull em fast-forward que traz commit de merge separável do repositório de origem → o que entrou por esse merge sai; os commits diretos continuam cobrados (limite conhecido).
- Merge commitado no turno sem conflito e sem edição → não acrescenta nada à lista.
- Merge commitado no turno com conflito resolvido, seguido de commit normal → cobra o arquivo do conflito e os do commit normal; os demais do outro lado, não.
- Dois merges no intervalo, um separável e um com mais de dois pais → o primeiro é separado; o segundo é cobrado inteiro, com a linha `[merge]`.
- Mais de 20 commits de merge no intervalo → nenhum é separado; diff único de hoje, com a linha `[merge]`.
- Merge aberto antes do turno e ainda aberto → mesmo tratamento; edição manual sem commit de turno anterior continua cobrada, como hoje.
- Vários repositórios na sessão, merge aberto em um só → o tratamento vale só nele; o outro é verificado como hoje.
- Git sem `merge-tree --write-tree`, merge com mais de dois pais ou erro do comando → cobra tudo desse merge; a linha `[merge]` traz o motivo.
- Todos os alterados vieram de merge separável e não há comando de `verify_on_stop` nem `key_parity` aplicável → o gate libera e notifica concluído, como em qualquer turno liberado, sem a linha `[merge]`.
- Merge aberto com `verify_on_stop` configurado e arquivo do outro lado casando `source_globs` → o comando roda, como hoje.

## Verificação ponta a ponta
1. Casos novos em `tests/run-tests.sh`, grupo `guardas`, cada um montando um repositório temporário com dois lados, a marca do início do turno gravada pelo `session-context.sh --plan-only` (como os casos de commit no turno) e uma regra `block`. O preparo fixa a data dos commits do outro lado no passado (`GIT_COMMITTER_DATE`), para o caso não depender de o commit e a marca caírem no mesmo segundo:
   - merge aberto, arquivo do outro lado casando `when` de `coupled_changes` → exit 0, sem `[merge]` na saída;
   - merge aberto com conflito não resolvido num arquivo que casa `when` → exit 2 citando o arquivo;
   - merge aberto, conflito resolvido à mão casando `when`, sem `require` → exit 2 citando o arquivo;
   - merge aberto, `when` disparado por arquivo editado à mão e `require` presente só em arquivo que veio do merge → exit 2;
   - merge aberto, `diff_deny`: linha proibida vinda do outro lado → exit 0; linha proibida escrita na resolução → exit 2 com `arquivo:linha`;
   - merge aberto com `verify_on_stop` falhando e arquivo do outro lado em `source_globs` → exit 2 (o comando roda);
   - commit normal no turno casando `when`, depois merge aberto sem tocar nesse arquivo → exit 2 citando o arquivo;
   - commit feito no turno numa branch, depois merge dessa branch → exit 2 com `[merge] não foi possível separar` e "commit feito neste turno";
   - commit de uma branch com data do autor anterior ao início do turno, refeito no turno com `--amend` (data do autor preservada, data do commit nova), depois merge dessa branch com o arquivo dele casando `when` → exit 2 com `[merge] não foi possível separar` e "commit feito neste turno";
   - merge aberto sem a marca do início do turno (gate chamado com outro `session_id`) → exit 2 com a linha `[merge]`;
   - merge commitado no turno sem conflito → exit 0; com conflito resolvido casando `when` → exit 2;
   - merge commitado no turno, `diff_deny`: linha proibida vinda do outro lado → exit 0; linha proibida escrita na resolução → exit 2 com `arquivo:linha` do arquivo atual;
   - merge commitado no turno com conflito resolvido, seguido de commit normal em outro arquivo, os dois casando `when` → exit 2 citando os dois e nenhum outro arquivo do outro lado;
   - dois merges no intervalo, um separável e um de três pais, cada um trazendo um arquivo que casa `when` → exit 2 citando só o arquivo do merge de três pais, com a linha `[merge]` e "mais de dois pais";
   - fast-forward no turno trazendo um commit de merge do outro lado, com o arquivo que casa `when` vindo só por esse merge → exit 0;
   - 21 commits de merge no intervalo, com arquivo do outro lado casando `when` → exit 2 com a linha `[merge]` e "mais de 20 merges";
   - `git merge-tree --write-tree` indisponível (git falso no PATH que falha nesse subcomando com status maior que 1) e arquivo do outro lado casando `when` → exit 2 com a linha `[merge]`;
   - dois repositórios numa pasta-mãe, merge aberto em um (arquivo do outro lado casando `when`) e edição normal violando a regra no outro → exit 2 citando só o segundo repositório.
2. `bash tests/run-tests.sh guardas` verde (casos novos) e `bash tests/run-tests.sh verify-gate` verde (fixtures sem merge de `coupled_changes` e `diff_deny`, com o mesmo resultado de antes); depois a suíte inteira `bash tests/run-tests.sh` verde (mudança de script).
3. `claude plugin validate` do plugin, que a suíte já roda, sem erro com a versão 0.10.13.
