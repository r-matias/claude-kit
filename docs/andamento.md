# Acompanhamento do suporte a Claude Code e Codex

## Retomada

**Próxima tarefa — [B2 · Centralizar raízes, caminhos e configuração](implementacao/02-nucleo.md#b2).** B1 ([S13](#s13)) e A9 ([S15](#s15)) estão feitos. Começar por [contratos.md](contratos.md) e pelos casos `configuracao-em-cadeia` e `conhecida-b2-segredos-no-filho`. Os cenários do aceite de B2 ainda sem transcrição (worktree, symlink, caminho com espaço e acento) entram nela antes de mexer na `lib.sh`.

| Ponto de controle | Último registro, em [S16](#s16) |
| --- | --- |
| Base conferida | `main` em `035bea5`, com a tag `v0.10.18`; `kit` 0.10.18, `ts-lsp` 0.1.2. Conferir o HEAD atual antes de editar. |
| Concluído | Fase 0, fase 1, [B1](#s13) e [A9](#s15). [Resultados da análise](plano-claude-code-codex.md#evidência-da-análise) e registros de [A1](#s04), [A2](#s05), [A3](#s06), [A4](#s07), [A5](#s08), [A6](#s09), [A7](#s10) e [A8](#s11). |
| Em andamento | Nenhum item. |
| Alterações sem commit deste trabalho | Só o registro da publicação ([S16](#s16)), neste arquivo. `CLAUDE.md` é local e ignorado pelo Git neste checkout. |
| Trabalho anterior a preservar | `SPEC.md` e `PLAN.md` de `docs/specs/gate-merge/` e `docs/specs/gate-fast-forward/` não são desta iniciativa. Foram commitados à parte, a pedido do usuário. Deixá-los intactos. |
| Bloqueios | Nenhum. |
| Próxima decisão de produto | Decidir se [A10](implementacao/01-claude-code.md#a10), aberto pela revisão de A9, vem antes de B2; a recomendação é que sim. Tomadas pelo usuário: cobrir PowerShell pelo guarda (A3), tirar do init toda instalação pré-aprovada (A4) e publicar a fase 1 e A9 antes da fase 2. |

**Pedido curto para uma sessão nova**

> Retome o suporte a Claude Code e Codex pelo docs/andamento.md. Execute o próximo item disponível, valide o resultado e atualize o andamento antes de encerrar.

## Como retomar numa sessão nova

1. Abrir a raiz do repositório. Ler a seção Retomada, a última entrada do histórico e o roteiro do item. Conferir a situação real com os comandos abaixo, inclusive arquivos novos que não aparecem no diff.
2. Se houver um item em curso, continuar do último passo registrado. Se a tarefa estiver bloqueada, verificar se a causa persiste. Sem trabalho em curso, selecionar o primeiro item pendente com dependências satisfeitas. Cada roteiro explicita a ordem. Se o painel divergir dos arquivos, reconciliar com o histórico e os testes antes de repetir trabalho.
3. Para um pedido de implementação, marcar o item `em curso` e anotar a base antes de editar. Por padrão, trabalhar em um item por sessão, como nos aditivos do projeto. Uma pergunta de status ou revisão documental não inicia a implementação.
4. Ao concluir um passo importante, interromper o trabalho ou preparar a compactação do contexto, atualizar a seção Retomada. Incluir o passo exato restante, arquivos já alterados, comandos em execução, resultado parcial e qualquer decisão ainda necessária.
5. Antes de encerrar, atualizar o quadro e acrescentar uma entrada em Histórico. Registrar falhas e testes não executados. Quando faltar prova de aceite, deixar o item `em validação`. Uma tarefa concluída pode estar sem commit. Commit, tag, push e publicação são ações distintas e dependem do pedido do usuário.
6. Conferir se a próxima tarefa aponta para o lugar certo e se outra pessoa conseguiria prosseguir apenas com estes arquivos. Se as três fases terminarem, registrar versão efetivamente liberada e limitações restantes.

```bash
git status --short --branch --untracked-files=all
git log -3 --oneline
git diff --stat
git diff --cached --stat
```

## Quadro de execução

Este quadro é a fonte do estado de cada item. Os roteiros definem escopo, arquivos, testes e condições de aceite. O [plano técnico](plano-claude-code-codex.md) guarda a análise, a arquitetura proposta e as referências oficiais. As sete etapas técnicas foram agrupadas em três fases com a preparação do núcleo antecipada para a fase 2.

Estados permitidos — `pendente`, `em curso`, `em validação`, `bloqueado` e `feito`. A coluna Registro aponta para a última sessão que tratou do item. Um bloqueio deve incluir causa e condição para retomar. Marcar `feito` apenas com evidência de aceite no histórico.

### Fase 0 · Análise e preparação

| Item | Estado | Registro |
| --- | --- | --- |
| [0.1 Inventário e testes exploratórios](plano-claude-code-codex.md#evidência-da-análise) | feito | [S01](#s01) |
| [0.2 Plano, roteiros e retomada](#como-retomar-numa-sessão-nova) | feito | [S02](#s02) |

### Fase 1 · Estabilizar o Claude Code

| Item | Estado | Registro |
| --- | --- | --- |
| [A1 Corrigir os metadados de setup](implementacao/01-claude-code.md#a1) | feito | [S04](#s04) |
| [A2 Ajustar permissões por caminho em map e drift](implementacao/01-claude-code.md#a2) | feito | [S05](#s05) |
| [A3 Alinhar confirmação de push em Bash e PowerShell](implementacao/01-claude-code.md#a3) | feito | [S06](#s06) |
| [A4 Reduzir pré-aprovações de execute e init](implementacao/01-claude-code.md#a4) | feito | [S07](#s07) |
| [A5 Avaliar comandos injetados e versão mínima](implementacao/01-claude-code.md#a5) | feito | [S08](#s08) |
| [A6 Verificar a ordem de formatação e avisos](implementacao/01-claude-code.md#a6) | feito | [S09](#s09) |
| [A7 Diagnosticar o limite de memória do ts-lsp](implementacao/01-claude-code.md#a7) | feito | [S10](#s10) |
| [A8 Validar e documentar a versão de referência](implementacao/01-claude-code.md#a8) | feito | [S11](#s11) |
| [A9 Deixar o agente limpar a própria pasta temporária](implementacao/01-claude-code.md#a9) | feito | [S15](#s15) |
| [A10 Conferir no projeto as formas que partem o alvo](implementacao/01-claude-code.md#a10) | pendente | [S15](#s15) |

### Fase 2 · Preparar o núcleo compartilhado

| Item | Estado | Registro |
| --- | --- | --- |
| [B1 Registrar contratos e criar testes de caracterização](implementacao/02-nucleo.md#b1) | feito | [S13](#s13) |
| [B2 Centralizar raízes e configuração](implementacao/02-nucleo.md#b2) | pendente | — |
| [B3 Separar política e formato dos eventos](implementacao/02-nucleo.md#b3) | pendente | — |
| [B4 Isolar estado, verificação e dispensas](implementacao/02-nucleo.md#b4) | pendente | — |
| [B5 Separar diagnóstico, regras e recursos de cada cliente](implementacao/02-nucleo.md#b5) | pendente | — |
| [B6 Comprovar compatibilidade com o Claude](implementacao/02-nucleo.md#b6) | pendente | — |
| [B7 Fortalecer a qualidade das especificações, dos planos e das verificações](implementacao/02-nucleo.md#b7) | pendente | [S03](#s03) |

### Fase 3 · Integrar e validar o Codex

| Item | Estado | Registro |
| --- | --- | --- |
| [C1 Gerar pacote e catálogo isolados](implementacao/03-codex.md#c1) | pendente | — |
| [C2 Instalar o piloto e testar kit-setup](implementacao/03-codex.md#c2) | pendente | — |
| [C3 Adotar projetos e controlar confiança](implementacao/03-codex.md#c3) | pendente | — |
| [C4 Adaptar agentes, spec, epic e plan](implementacao/03-codex.md#c4) | pendente | — |
| [C5 Tratar comandos e confirmações](implementacao/03-codex.md#c5) | pendente | — |
| [C6 Proteger patches e processar edições](implementacao/03-codex.md#c6) | pendente | — |
| [C7 Integrar contexto, compactação, gate e notificações](implementacao/03-codex.md#c7) | pendente | — |
| [C8 Adaptar map, drift, hunt e fix](implementacao/03-codex.md#c8) | pendente | — |
| [C9 Adaptar design e revisão visual](implementacao/03-codex.md#c9) | pendente | — |
| [C10 Executar e retomar planos nos dois sentidos](implementacao/03-codex.md#c10) | pendente | — |
| [C11 Validar plataformas, instalação e reversão](implementacao/03-codex.md#c11) | pendente | — |
| [C12 Consolidar matriz de suporte e distribuição](implementacao/03-codex.md#c12) | pendente | — |

## Decisões e limites

- **Ordem proposta** — corrigir o Claude, preparar o núcleo e integrar o Codex CLI local. As versões sugeridas `0.10.17+`, `0.11.0`, `0.12.0` experimental e `1.0.0` estável são marcos possíveis. A fase 1 saiu como `kit` 0.10.17; as demais não foram reservadas nem criadas.
- **Arquitetura proposta** — mesma configuração `.claude/kit.json` e mesmo formato dos artefatos. Manter `kit@claude-kit` e gerar `kit@stack-kit` para Codex. Confirmar as decisões de distribuição antes de C1. O `ts-lsp` continua no Claude até haver integração comprovada no outro cliente.
- **Riscos em aberto** — C5 deve impedir liberação indevida de `ask`. C6 deve inspecionar `apply_patch` inteiro. B4 deve impedir perda da base entre sessões. A instalação isolada do pacote atual não atende a esses critérios.
- **Fora da trilha obrigatória** — submissão ao diretório oficial da Anthropic, escolha de licença e ícones, publicação externa e expansão para outros clientes. Reabrir com escopo próprio se solicitado.

## Validação comum

Ler [CONTRIBUTING.md](../CONTRIBUTING.md#testes). Rodar na raiz, em Bash ou Git Bash. Para mudanças só de texto, usar `bash tests/run-tests.sh --changed`. Alterações em scripts ou hooks exigem a suíte completa com `bash tests/run-tests.sh` e `bash -n` em cada shell alterado. Não editar `tests/run-tests.sh` durante a execução. Para mudanças em skills, agentes e manifestos, incluir a validação estrita descrita em [A8](implementacao/01-claude-code.md#a8).

Registrar a versão do cliente, sistema, shell e diferença entre scripts do checkout e plugin instalado em cache. Testes ao vivo usam sessões reais e podem gerar custo. Seguir a autorização da sessão e distinguir o que foi simulado. Não substituir revisão independente ausente por aprovação própria. Para arquivos públicos, omitir caminhos pessoais, e-mails, credenciais e dados de projetos consumidores.

## Histórico

Adicionar registros em ordem cronológica. Incrementar o último ID e usá-lo como título de nível 3 para criar um link estável, com data e item na primeira linha. Preservar as entradas antigas.

### S01

**30/12/2026 · 0.1 · Análise inicial** — Base `3ee41d4`, Windows, Claude Code 2.1.357 e Codex CLI 0.180.0.

- **Entregue** — [Plano técnico](plano-claude-code-codex.md), inventário de 232 arquivos, testes de catálogo em perfil temporário e reprodução de três problemas com entradas simuladas e estado local.
- **Evidência** — validação estrita dos três alvos aprovada. O YAML de `setup` falhou no PyYAML. `--changed` teve 30 sucessos e uma falha por restrição de `Get-CimInstance` na sandbox. A repetição fora dela passou nas 31 checagens. [Tabela de resultados](plano-claude-code-codex.md#evidência-da-análise).
- **Faltou** — implementar correções, rodar a suíte completa e provar o funcionamento com os dois clientes reais. Sem commit ou publicação.

### S02

**30/12/2026 · 0.2 · Organização das próximas sessões** — Mesma base de S01.

- **Entregue** — este painel, roteiros 01 a 03, entrada para o Codex em [AGENTS.md](../AGENTS.md), ponteiro no `CLAUDE.md` local e conexões no plano técnico e em `CONTRIBUTING.md`. Em outro clone, consultar o painel diretamente se o arquivo local não existir.
- **Evidência** — Windows com Git Bash, `bash tests/run-tests.sh --changed` fora da sandbox, 31 passaram e 0 falharam. `git diff --check` sem erros. Conferência dos 213 links locais e da correspondência dos 26 itens com os roteiros. O teste A1 reproduziu o erro original. Com a descrição entre aspas apenas em memória, os 21 cabeçalhos passaram. A correção ainda precisa ser gravada em A1.
- **Decisão** — separar o estado atual do histórico e das instruções técnicas. O código dos plugins ficou intacto. As reproduções de S01 não contam como implementação.
- **Próximo passo** — A1, começando pelo teste do YAML original. Nenhum commit ou publicação.

### S03

**30/12/2026 · B7 · Planejamento** — Codex, Windows, `main` em `3ee41d4`. Por solicitação do usuário, incluímos [B7](implementacao/02-nucleo.md#b7) no quadro e no roteiro da fase 2. A revisão de um plano mostrou que verificações de estado e de links podiam aprovar dados inválidos.

- **Escopo** — apenas `docs/andamento.md` e `docs/implementacao/02-nucleo.md`. B7 continua pendente, sem alteração de regras, agentes ou testes nesta sessão.
- **Evidência** — `bash tests/run-tests.sh --changed` em Git Bash, em cópia temporária de `3ee41d4` com a documentação local e sem as alterações de código de A1. Passaram 31 checagens, sem falhas. Conferidos os 86 links locais dos dois documentos, a sequência B1 a B7 e os sete subitens de B7.
- **Próximo passo** — preservar a ordem do quadro. Retomar B7 após B6 e levar a comparação com o Codex para C4 e C10. Sem bloqueio documental, commit ou publicação.

### S04

**30/12/2026 · A1 · Metadados da skill setup** — Estado `feito`. Base `main` em `3ee41d4`, Windows com Git Bash, Claude Code 2.1.357, Python 3.13.4 e PyYAML 6.0.3.

- **Entregue** — descrição entre aspas em [setup/SKILL.md](../plugins/kit/skills/setup/SKILL.md#L3), com o mesmo texto e as demais linhas intactas. Checagem nova em `g_estaticas` de [run-tests.sh](../tests/run-tests.sh#L3155), que acusa valor de cabeçalho sem aspas com `: `, ` #` ou `:` no fim em skills e agentes dos dois plugins. Usa só awk, sem dependência nova na CI, e não substitui um analisador YAML completo. As âncoras para `run-tests.sh` nos documentos foram ajustadas às novas linhas.
- **Evidência** — o teste do roteiro falhou antes da edição com `mapping values are not allowed here` e passou depois nas 11 skills e nos 10 agentes. `claude plugin validate plugins/kit --strict --json` sem erros nem avisos. A checagem nova falha com os arquivos de `HEAD` e passa com os atuais. `--changed`, antes de alterar o runner, teve 31 sucessos e 0 falhas.
- **Suíte completa** — 1226 passaram e 1 falhou em 885 s. A falha foi `fork: Resource temporarily unavailable` em um caso de `guard-bash.sh` (script baixado e executado com `sudo`). O grupo `guard-bash.sh`, repetido sozinho, passou nos 402 casos, inclusive nesse. A suíte inteira não foi repetida. Dois casos de symlink foram pulados por falta de suporte no sistema.
- **Faltou** — invocação real de `/kit:setup`, prevista em A8. Linux e macOS não foram testados. O `CHANGELOG` fica para a entrega da fase. O validador também aponta licença e ícone ausentes para o diretório oficial, fora da trilha obrigatória. Sem revisão independente, commit ou publicação.
- **Próximo passo** — A2, removendo só as regras `Write(caminho)` redundantes de `map` e `drift` e trocando o teste literal por verificação de escopo.

### S05

**30/12/2026 · A2 · Permissões por caminho em map e drift** — Estado `feito`. Base `main` em `3ee41d4` com A1 sem commit, Windows com Git Bash, Claude Code 2.1.357. Sessões reais autorizadas pelo usuário.

- **Entregue** — removidas as seis regras `Write(caminho)` de [map](../plugins/kit/skills/map/SKILL.md#L6) e a de [drift](../plugins/kit/skills/drift/SKILL.md#L6), com todas as `Edit(caminho)` mantidas. A asserção literal virou uma [verificação de escopo](../tests/run-tests.sh#L3205) em todas as skills do `kit`: lista exata em `map` e `drift`, nenhuma regra de escrita nas outras. O teste de permissões ganhou 12 casos, com o `allowed-tools` lido das skills reais. `design.md` e `CONTRIBUTING.md` atualizados.
- **Asserções locais** — suíte completa com 1228 sucessos e 0 falhas em 770 s. A verificação de escopo acusou as cinco alterações de prova (regra a menos, regra ampla, `Write` sem caminho, `Write(caminho)` e `Edit` em outra skill) e os arquivos de `HEAD`. Depois da suíte só mudaram os dois scripts de teste ao vivo e documentos.
- **Ensaios reais** — `run-permissions-live-test.sh` em modo padrão com Haiku, 19 de 19. `Write` e `Edit` liberados em `docs/codemap*.md`, na raiz e em repositório filho, e em `DRIFT.md`. Destinos alheios negados. O mesmo teste com os arquivos de `HEAD` deu resultado igual, logo as regras removidas não tinham efeito. `run-drift-live-test.sh`, 11 de 11.
- **Falhas no caminho** — as primeiras execuções acusaram 12 casos de permissão e 1 de drift por defeito dos verificadores (conversão de caminho do Git Bash, caminho relativo e barra invertida). Corrigidos e repetidos do início ao fim.
- **Limite** — `.claude/rules/map-*.md` e `kit-codemap*.md` seguem pedindo confirmação, porque `.claude/` é caminho protegido do Claude Code. O ensaio prova o pedido, com e sem as duplicatas, e não a gravação depois de confirmada. O `/kit:map` completo não foi executado e fica para A8. As regras `Edit` desses destinos foram mantidas, como pede o roteiro. Linux e macOS não testados. Sem revisão independente, commit ou publicação.
- **Próximo passo** — A3, a partir da decisão sobre cobrir PowerShell no grupo de push.

### S06

**30/12/2026 · A3 · Confirmação de push em Bash e PowerShell** — Estado `feito`. Base `main` em `3ee41d4` com A1 e A2 sem commit, Windows com Git Bash, Claude Code 2.1.357. Escopo e sessões reais autorizados pelo usuário.

- **Descoberta** — a [documentação](https://code.claude.com/docs/en/tools-reference) diz que, no Windows com Git Bash, um deny de Bash desliga a ferramenta PowerShell e uma regra `PowerShell(...)` com escopo a mantém ligada. Medido pela lista de ferramentas do início da sessão, sem chamada a modelo: `deny` de `Bash(wget *)` deixa só o Bash; somar `ask` de `PowerShell(git push *)` traz o PowerShell de volta; `deny` de `PowerShell` inteiro vence.
- **Decisão do usuário** — cobrir pelo guarda, e não por regra no settings. Vale para projeto já configurado, sem mudar o settings dele.
- **Entregue** — com `push` em `permissions.groups`, o `guard-pwsh.sh` pede confirmação em `git push` que não foi negado, e nega em `bypassPermissions`. A lógica fica em [guard-bash.sh](../plugins/kit/scripts/guard-bash.sh), e a leitura do grupo `segredos` passou a usar a mesma função. `kit.json` ilegível conta como grupo ligado. O grupo continua gravando só `Bash(git push *)`. Descrição do grupo e documentação atualizadas.
- **Testes locais** — 19 casos novos em `guard-pwsh.json`, 10 deles falhando antes da mudança, e dois casos no grupo `setup` (sem regra `PowerShell(...)`; reparo idempotente que preserva `allow`, `ask` e `deny`). Suíte completa com 1243 sucessos e 1 falha em 930 s, por `fork: Resource temporarily unavailable` em `tee ${DIR}/.env`. O grupo `guard-bash.sh`, repetido sozinho, passou nos 402 casos, inclusive nesse. Depois, `--changed` com o código final, que inclui os grupos de guarda e do kit, passou nas 1249 checagens, sem falhas, em 793 s. Validação estrita do plugin aprovada.
- **Ensaio real** — `run-guards-live-test.sh`, 11 de 11, quatro deles novos, com remoto local descartável. Com o grupo, o push não chegou ao remoto nas duas ferramentas, e no PowerShell a saída traz o motivo do guarda. Sem o grupo, chegou nas duas. No `-p` o pedido vira negação; a pergunta na tela de uma sessão interativa não foi observada.
- **Limite** — Alias do git escapa do guarda. (Corrigido em A8: aqui se dizia que `Git push` com maiúscula também escapava; ele é coberto.) No Bash vale só o texto da regra, então `git -C <pasta> push` pode não casar com ela; não foi testado e ficou fora do escopo escolhido. Em `bypassPermissions`, a regra `ask` do Bash pode passar direto, como o README avisa. Linux e macOS não testados. `CHANGELOG` fica para a entrega da fase. Sem revisão independente, commit ou publicação.
- **Próximo passo** — A4, pelo `allowed-tools` de `execute`.

### S07

**30/12/2026 · A4 · Pré-aprovações de execute e init** — Estado `feito`. Base `main` em `3ee41d4` com A1 a A3 sem commit, Windows com Git Bash, Claude Code 2.1.357. Retirada das instalações e sessões reais autorizadas pelo usuário.

- **Descoberta** — medido em sessões reais com o cabeçalho antigo do `execute`: `Bash(git branch *)` criou branch, e `Bash(git -C * diff *)` também, por `git -C . branch diff HEAD`, porque o `*` casa qualquer texto. `git branch --show-current` e `git diff` simples passam sem regra nenhuma; `git -C <repo> diff` não. A liberação da skill chega aos subagents que ela chama.
- **Entregue** — o [execute](../plugins/kit/skills/execute/SKILL.md#L6) libera só `git branch --show-current` e perdeu a regra `git -C`. O diff das waves sai pelo modo novo `diff` de [wave-base.sh](../plugins/kit/scripts/wave-base.sh), que só aceita hash ou `HEAD` e, no fim, `--name-only`. O `code-reviewer` foi avisado de que pode rodar esse comando. O [init](../plugins/kit/skills/init/SKILL.md#L6) perdeu as nove instalações globais: depois do "sim", o Claude Code pede a confirmação dele em cada uma, e a negada vira aviso.
- **Testes locais** — suíte completa, 1251 sucessos e 0 falhas em 821 s. Novos: modo `diff` e checagem estática de instalação e de git que altera o repositório em `allowed-tools`, que acusou os dois arquivos de `HEAD`. Validação estrita do plugin aprovada. Durante a suíte só mudaram uma aspa no texto do `code-reviewer` e âncoras de documentos.
- **Ensaio real** — `run-permissions-live-test.sh`, 34 de 34, 15 deles novos, incluindo leitura do plugin com e sem a permissão. O `execute` carrega sem commits e não cria branch. Com o cabeçalho do `init`, `npm install -g` e `go install` são negados; o controle com permissão mostra que o simulado é o que roda. O `/kit:init` com resposta "Cancelar", mesmo com Bash e escrita liberados, mostrou a proposta com o `gopls` e não gravou nem instalou nada. A primeira execução teve 2 falhas dos verificadores, corrigidas antes da repetição completa.
- **Limite** — o `/kit:execute` completo com revisores usando o `wave-base.sh diff` não foi executado; fica para A8 (`run-execute-live-test.sh`). O cancelamento foi por resposta no prompt, não pela tela. O init ainda pré-aprova `git init` e `merge-json.sh`, que gravam; só o texto da skill os segura antes do "sim". `git diff *` continua no `execute` e aceita `--output`, que grava arquivo. Linux e macOS não testados. `CHANGELOG` fica para a entrega da fase. Sem revisão independente, commit ou publicação.
- **Próximo passo** — A5, pelo inventário dos comandos injetados.

### S08

**30/12/2026 · A5 · Comandos injetados e versão mínima** — Estado `feito`. Base `main` em `3ee41d4` com A1 a A4 sem commit, Windows com Git Bash, Claude Code 2.1.357.

- **Inventário** — os 12 usos previstos, em `init` (4), `map` (2), `execute` (2), `fix` (2) e `hunt` (2), todos consultas ao git. Nenhum foi alterado.
- **Entregue** — checagem em `g_estaticas` de [run-tests.sh](../tests/run-tests.sh), que roda na CI das três plataformas: lista exata, com o texto de cada comando, nas formas `` !`...` `` e bloco ` ```! `, em qualquer `.md` dos plugins. README, `reference.md` e `design.md` passam a dizer que `PreToolUse` não cobre comando injetado.
- **Decisão técnica** — mínimo mantido em 2.1.295 e `PreSkillShellCommand` não registrado. A [documentação](https://code.claude.com/docs/en/hooks#preskillshellcommand) exige 2.1.332, trata `ask` como negação e aceita `onFailure`. O hook só acrescentaria inspeção de skills de terceiros, ao custo de cerca de 225 ms por comando (média de 10 execuções de `guard-bash.sh`) e do mínimo mais alto. Motivos em [design.md](design.md). Diagnóstico, hooks e changelog não mudam.
- **Evidência** — grupo de checagens estáticas em cópia temporária sem Git, 36 sucessos e 0 falhas. A contraprova da própria suíte detecta comando desconhecido em linha, no meio da linha, em bloco e em arquivo auxiliar. A suíte completa não foi repetida: desde a de S07 só mudaram essa checagem e documentos.
- **Limite** — a checagem é mais larga que o Claude Code (acusa também `!` colado em outro caractere, que ele não executa). O carregamento real de `fix`, `hunt` e `map` não foi repetido; `run-skills-live-test.sh` fica para A8. Efeito do evento desconhecido em `hooks.json` de plugin, em versão antiga, não está documentado nem foi testado. CI ainda não rodou com a mudança. Sem revisão independente, commit ou publicação.
- **Próximo passo** — A6, pelos hooks de `PostToolUse`.

### S09

**30/12/2026 · A6 · Ordem de formatação e avisos** — Estado `feito`. Base `main` em `6901b89`, Windows com Git Bash, Claude Code 2.1.357.

- **Problema confirmado** — `format.sh` e `advise.sh` eram dois hooks do mesmo evento, que [rodam em paralelo](https://code.claude.com/docs/en/hooks). Rodando os dois scripts juntos com um formatter que insere uma linha, o aviso citou a linha 2 e o arquivo final a tinha na 3.
- **Entregue** — [post-edit.sh](../plugins/kit/scripts/post-edit.sh), único hook de `PostToolUse`, roda o formatter e depois o aviso. Formatter que falha mantém exit 2, com o erro e os avisos juntos no stderr. O formatter é interrompido em 60 s, com os processos filhos; o hook tem 80 s, porque o Claude Code descarta a saída de hook que estoura o tempo. `format.sh` e `advise.sh` não mudaram.
- **Testes** — suíte completa com 1263 sucessos e 0 falhas em 867 s. Novos: 8 casos em `post-edit.json` (linha final, linha removida, falha, formatter ausente, limite, sem formatter, nenhuma regra, sem `kit.json`), dois arquivos em paralelo sem repetir aviso, registro e tempos no `hooks.json`, e `post-edit.sh` sem jq. Validação estrita do plugin aprovada.
- **Limite** — tudo com entrada simulada; nenhuma sessão real editou arquivo com o hook novo, o que fica para A8. Custo medido de cerca de 0,4 s a mais por edição no Git Bash (uma execução de cada). A interrupção do formatter não foi testada com programa nativo do Windows, só com processo do Git Bash. Linux e macOS não testados. Sem revisão independente, commit ou publicação.
- **Próximo passo** — A7, pelo `guard.mjs`.

### S10

**30/12/2026 · A7 · Limite de memória do ts-lsp** — Estado `feito`. Base `main` em `db663c4`, Windows com Git Bash, Claude Code 2.1.357.

- **Problema confirmado** — com a consulta de processos respondendo vazia e com sucesso, o guard antigo somava 0 MB e o teto da árvore deixava de valer sem aviso. Quando a consulta falhava, o aviso trazia o comando inteiro no lugar da causa, e só no stderr do servidor.
- **Entregue** — [guard.mjs](../plugins/ts-lsp/scripts/guard.mjs) trata consulta sem a memória do servidor como falha, informa o motivo e ganhou `--check`, que testa a medição sem subir servidor. O `setup.sh status`, usado por `/kit:setup` e `/kit:init`, roda esse teste quando o `ts-lsp` está habilitado e mostra `aviso ts-lsp` se falhar. Guard sem `--check` (0.1.1 instalado) não é chamado. README separa o limite de heap do teto da árvore.
- **Testes** — seis novos e um ampliado: `--check`, consulta ausente e consulta vazia com o stdout do protocolo intacto, e quatro casos do `status`. O encerramento acima do teto, com exit 1, continua passando. `node --check` e validação estrita do `ts-lsp` e do `kit` aprovados com o código final.
- **Suíte completa** — não houve execução inteira sem falhas. A primeira, com 1269 sucessos e 1 falha, achou um defeito real desta entrega: sem `settings.local.json`, o aviso não saía. Corrigido. A segunda, já com o código final, teve 1266 sucessos e 3 falhas em 4545 s, com a máquina ocupada por outras sessões. Um `verify-gate.sh` travou no `fork` por mais de uma hora e foi encerrado à mão, o que derrubou o caso dele (`programa ausente`); as outras foram `2002 arquivos em ate 30s` (54 s) e `ui capture` de app que não responde. Repetidos sozinhos, com `--jobs 1`, os três grupos passaram: 4, 54 e 143 casos.
- **Limite** — a falha de medição foi simulada; não foi repetida numa sandbox real. O `status` mede no ambiente do Bash, que pode ter permissões diferentes das do LSP. O `/kit:setup` não foi executado em sessão real com o aviso. Linux e macOS não testados. A versão do `ts-lsp` não mudou: como ele tem alteração própria, precisa de versão nova na entrega da fase. Commit local a pedido do usuário. Sem revisão independente, push ou publicação.
- **Próximo passo** — A8, pela revisão de A1 a A7 e pelas validações estritas.

### S11

**30/12/2026 · A8 · Versão de referência do Claude** — Estado `feito`. Base `main` em `2ff60f3`, `kit` 0.10.16 e `ts-lsp` 0.1.1 com as mudanças da fase, Windows com Git Bash, Claude Code 2.1.357. As cinco sessões reais do roteiro foram autorizadas pelo usuário.

- **Primeira revisão independente** — reprovou com três achados, corrigidos. O grupo `push` não valia no PowerShell com repositórios filhos (`cwd` no filho, `cd` ou `-C`). O `post-edit.sh` saía em silêncio sem pasta temporária. O teste do limite não provava a morte dos processos filhos do formatter; agora prova, e acusou a alteração feita de propósito no script. Também estava errado o registro de que `Git push` com maiúscula escapava.
- **Segunda revisão** — só das correções, reprovou com um achado, anterior à fase: em `git -C "<pasta com espaço>"`, o guarda perdia o subcomando. Confirmado passando o comando ao script do guarda, no Bash e no PowerShell: `git reset --hard` saía sem negação. Corrigido em [guard-bash.sh](../plugins/kit/scripts/guard-bash.sh), também para `git -c` com valor entre aspas. Os três achados menores foram tratados. Essa última correção não passou por uma terceira revisão.
- **Testes locais** — suíte completa com o código final, 1287 sucessos e 0 falhas em 788 s. Dois casos de symlink são pulados por falta de suporte no sistema. Validação estrita do marketplace, do `kit` e do `ts-lsp` aprovada; licença e ícone ausentes seguem fora da trilha.
- **Sessões reais** — com o pacote do checkout: skills 7 de 7, permissões 34 de 34, drift 11 de 11 e guardas 11 de 11. A de guardas foi repetida com o código final; as outras rodaram antes da correção de `git -C`.
- **Adoção** — 26 sucessos e 3 falhas, todas por expectativa antiga de [run-adopt-test.sh](../tests/run-adopt-test.sh): `ts-lsp` no lugar do plugin oficial, `/kit:design` na última linha em projeto com tela e `sandbox.network` sem o grupo `sandbox`. As três asserções corrigidas passam sobre as saídas guardadas dessa execução. A sessão não foi repetida.
- **Entregue** — correções acima, casos novos de fixture, campo `wait` no runner, documentação e `CHANGELOG` na seção "Não publicado". A versão dos manifestos não mudou, porque não há publicação.
- **Limites aceitos** — sem prova em sessão real: `/kit:setup`, `/kit:map` e `/kit:execute` completos, o efeito do `post-edit.sh` numa edição e a pergunta de push na tela. O usuário optou pelas cinco sessões do roteiro, sem `run-execute-live-test.sh`. Linux e macOS não testados; a CI ainda não rodou com as mudanças de A7 e A8.
- **Pendências fora do escopo** — com o `cwd` num repositório filho, o grupo `segredos` do guarda não lê o `kit.json` da pasta-mãe. A referência agora diz isso; avaliar em B2. O guarda também nega heredoc de script cujo texto cita comando destrutivo, como edição de fixture por `python`; usar Edit ou Write.
- **Próximo passo** — B1, depois da decisão do usuário sobre publicar a fase 1.

### S12

**31/12/2026 · Publicação da fase 1** — `kit` 0.10.17 e `ts-lsp` 0.1.2, tag `v0.10.17` em `598cc92`. Publicação autorizada pelo usuário.

- **CI antes da tag** — em `c706368`, Windows e Ubuntu passaram e o macOS falhou em um teste, o de dois arquivos em paralelo no [post-edit.sh](../plugins/kit/scripts/post-edit.sh). A formatação e os avisos saíam certos, mas o bash 3.2 escrevia `Terminated: 15` no stderr ao encerrar o temporizador. O `kill` e o `wait` passaram para o mesmo grupo silenciado, em `598cc92`.
- **CI do código publicado** — [execução 52887367286](https://github.com/r-matias/claude-kit/actions/runs/52887367286) aprovada nos três sistemas: Ubuntu 1261, Windows 1286 e macOS, com o bash 3.2 do sistema, 1266 sucessos, sem falhas. Isso cobre a falta de Linux e macOS anotada em S11.
- **Testes locais da correção** — `--changed` com 222 sucessos e 0 falhas no Windows. A suíte completa local não foi repetida; a da CI rodou com o código final.
- **Instalações** — as instalações locais cujas pastas existem foram atualizadas para as versões novas. Vale nas sessões abertas depois de `/reload-plugins`.
- **Limites** — seguem os de S11 sobre sessões reais. A correção do `post-edit.sh` não teve revisão independente.
- **Próximo passo** — B1.

### S13

**31/12/2026 · B1 · Contratos e testes de caracterização** — Estado `feito`. Base `main` em `d76ea17`, Windows com Git Bash, Claude Code 2.1.357. Nenhum script do plugin mudou.

- **Entregue** — [contratos.md](contratos.md), com entradas, códigos, vereditos e efeitos em disco dos scripts do `kit`. [contracts.sh](../tests/contracts.sh) e 20 transcrições em [tests/contracts/](../tests/contracts/), que a suíte compara por inteiro. `groups_for_file` leva os scripts e os arquivos novos a esses grupos.
- **Aceite** — contrato dos guardas, `{files}`, planos ativos, merge e fast-forward têm caso próprio. Cinco casos `conhecida-*` separam os defeitos aceitos: quatro colisões entre sessões (B4) e o grupo `segredos` da pasta-mãe com o `cwd` no filho (B2).
- **Execução de referência** — suíte completa com 1307 sucessos e 0 falhas em 814 s: os 1287 de S11 mais os 20 contratos.
- **Contraprova** — numa cópia, `deny` com exit 2, `kit-skip` não apagado e snapshot sem o gatilho reprovaram os 9 casos que dependem deles; os outros 11 passaram.
- **Achado** — o gate verde consome o `kit-skip` mesmo sem regra violada. Está no contrato; considerar em B4.
- **Limites** — Linux e macOS não testados: o WSL desta máquina não tem `jq`, e a CI só roda no push. As transcrições normalizam caminhos dos três sistemas, mas isso só foi provado no Windows. As chamadas são simuladas, sem sessão real. Commit local a pedido do usuário. Sem revisão independente, push ou publicação.
- **Próximo passo** — B2. No primeiro push, conferir os grupos `contratos_*` na CI.

### S14

**31/12/2026 · A9 · Planejamento** — Base `main` em `0478dd8`. O usuário pediu a melhoria depois que o guarda bloqueou a limpeza de uma cópia temporária criada em B1.

- **Escopo** — só o roteiro e este painel. Nenhum script mudou.
- **Causa confirmada** — `rm_target_unsafe`, em [guard-bash.sh](../plugins/kit/scripts/guard-bash.sh), só libera o que está abaixo da pasta do projeto. Não há exceção para a pasta temporária da sessão.
- **Medição** — o scratchpad desta sessão tem 2,4 MB. O diretório temporário inteiro do Claude Code tem 6,2 GB, somando todas as sessões e projetos. Falta separar o que é sobra, de quem e de quando (passo 4).
- **Próximo passo** — A9, passo 1.

### S15

**31/12/2026 · A9 · Limpeza da pasta temporária** — Estado `feito` em 01/01/2027. Base `main` em `0478dd8`, Windows com Git Bash, Claude Code 2.1.357.

- **Identificação** — a entrada dos hooks traz `scratchpad_dir`, documentado como campo comum a partir do Claude Code 2.1.257 ([hooks](https://code.claude.com/docs/en/hooks)). O guarda usa só esse campo, sem deduzir pelo formato do caminho; não foi preciso decisão do usuário.
- **Guarda** — `in_scratch`, em [guard-bash.sh](../plugins/kit/scripts/guard-bash.sh), libera remoção recursiva de caminho literal abaixo da pasta, conferido também depois de resolver symlink e junction. O comando inteiro também precisa ser simples (`scratch_cmd_plain`): só remoção direta, `ls` e `echo`, com palavras sem espaço, expansão ou escape. O `find` que apaga continua só no projeto.
- **Origem das sobras** — os scripts do kit já apagam os próprios temporários. A suíte passou a usar `kit-suite.*` e remove as de mais de um dia, deixadas por execução interrompida à força. O início da sessão lembra o agente de apagar cópias, clones e builds.
- **Sobras antigas** — 6,2 GB no diretório temporário do Claude Code, dos quais 5,2 GB de uma única sessão, com cópias repetidas de um build. O cliente apaga a pasta junto com a transcrição (`cleanupPeriodDays`, padrão de 30 dias), e o que passa de 30 dias somava 0 MB. Por isso não há comando novo de limpeza. A pasta de 5,2 GB foi apagada depois pelo usuário.
- **Revisão independente** — quatro rodadas. A primeira achou `..` depois de atalho, entre aspas com espaço, em chaves ou escapado. A segunda achou outras formas de partir o alvo (atalho com espaço no nome, `%VAR%` com vírgula, escape unicode, continuação de linha, atalho movido na mesma linha), e a lista de proibições virou a lista do que é permitido. A terceira achou `cd` que falha antes de alvo relativo e `/x` lido como opção no PowerShell; `cd` saiu da lista e palavra que começa por barra nega nesse modo. A quarta aprovou. Sugestão menor em aberto: um caso para alvo relativo com a pasta corrente dentro da temporária, conferido à mão pelo revisor.
- **Testes** — suíte completa com 1415 sucessos e 0 falhas em 859 s, sobre o código final: os 1307 de S13, 107 casos `temporaria` e o contrato `pasta-temporaria`. Os outros contratos não mudaram. Depois dela só mudou documentação.
- **Limites** — pasta temporária com espaço no caminho segue bloqueada, e o lembrete não sai. `cd`, `cmd /c`, redirecionamento ou outro comando na mesma linha negam a limpeza; a mensagem orienta a repetir só com a remoção. Atalhos dentro da subpasta apagada não são conferidos, como já era no projeto. Linux e macOS não testados.
- **Sessão real** — autorizada e tentada duas vezes com `claude -p` e o plugin deste checkout, sem e com as configurações do usuário. Inconclusivas: nas duas, o modelo respondeu que não tinha pasta temporária no contexto e nenhum comando rodou. Em 01/01/2027, uma sessão interativa com o plugin deste checkout (Claude Code 2.1.357, Windows) recebeu o lembrete novo no início, criou `copia` e `fica` na pasta temporária e apagou `copia` com `rm -rf` pelo caminho completo, sem bloqueio. No disco restou só `fica`. O modo PowerShell foi conferido só pela suíte. A sessão usou a versão anterior às duas últimas correções; o formato do comando dela segue liberado, com caso na suíte.
- **Achado fora do escopo** — três formas equivalentes já passavam para alvo dentro do projeto. Registradas em [A10](implementacao/01-claude-code.md#a10).
- **Próximo passo** — B2, salvo decisão de fazer A10 antes.

### S16

**01/01/2027 · Publicação de B1 e A9** — `kit` 0.10.18, tag `v0.10.18` em `035bea5`. Publicação autorizada pelo usuário.

- **CI antes da tag** — em `1cc153d`, o Ubuntu passou; macOS e Windows falharam só nos contratos, que nunca tinham rodado na CI. A pasta temporária dos servidores fica atrás de symlink (macOS) ou de nome curto 8.3 (Windows). Corrigido em [contracts.sh](../tests/contracts.sh), sem mudar o plugin: cada caso roda no caminho resolvido. Conferido no Windows com pasta normal e de nome curto.
- **CI do código publicado** — [execução 53215686881](https://github.com/r-matias/claude-kit/actions/runs/53215686881) aprovada nos três sistemas: Ubuntu 1387, macOS 1392 e Windows 1370 sucessos, sem falhas. No Windows o navegador do servidor não abriu e a captura de telas foi pulada; ela tinha passado em `1cc153d`, com o mesmo código do plugin.
- **Para B2** — com a pasta da sessão atrás de symlink ou de nome curto, o contexto mostra o caminho completo no lugar do nome do projeto, e a lista de repositórios guardada é regravada. Os contratos agora evitam esse cenário; B2 deve cobri-lo com caso próprio.
- **Instalações** — as instalações locais cujas pastas existem foram atualizadas. Vale nas sessões abertas depois de `/reload-plugins`.
- **Limites** — a limpeza da pasta temporária não foi repetida em sessão real com a versão final.
- **Próximo passo** — A10, se o usuário confirmar a ordem; senão, B2.

## O que registrar ao final de cada sessão

| Campo | Informação suficiente para retomar |
| --- | --- |
| Identificação | ID da sessão, data, item, estado, cliente, branch e revisão inicial. |
| Entrega parcial ou final | Mudanças observáveis e caminhos dos arquivos editados, inclusive novos e não rastreados. |
| Evidência | Comandos efetivamente executados, contagens, falhas, testes omitidos e motivo. Se algo segue rodando, indicar como localizar a saída. |
| Revisão e decisões | Achados resolvidos e pendentes, decisões tomadas, responsável por decisão externa e impacto na próxima fase. |
| Git e entrega | Distinguir alterações locais, commit com hash, versão, tag e publicação, quando existirem. |
| Continuação | Primeira ação concreta, caminho, resultado esperado e condição para remover eventual bloqueio. Atualizar também o topo e a linha do item no quadro. |
