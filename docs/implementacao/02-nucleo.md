# Fase 2 · Preparar o núcleo compartilhado

[Andamento e histórico](../andamento.md#quadro-de-execução) · [Arquitetura proposta](../plano-claude-code-codex.md#arquitetura-proposta) · [Fase 1](01-claude-code.md) · [Fase 3](03-codex.md)

**Entrada** — [A8](01-claude-code.md#a8) aceito e resultados registrados. Esta fase antecipa a parte comum das etapas técnicas 2, 3 e 5. O objetivo é separar as regras do formato de cada cliente e manter o Claude utilizável a cada mudança. Seguir B1 a B7 em ordem. Registrar andamento e resultados no painel.

## B1

### Congelar o comportamento observável antes da extração

**Onde** — [hooks.json](../../plugins/kit/hooks/hooks.json), [fixtures](../../tests/fixtures/), [runner](../../tests/run-tests.sh), [referência](../reference.md) e [exemplo de configuração](../../plugins/kit/templates/kit.example.json).

Levantar entradas, saídas, códigos de retorno e efeitos em disco dos scripts da versão aceita em A8. Cobrir ausência de decisão, `deny` com saída 0, `ask`, bloqueio com saída 2, avisos, continuação e encerramento. Capturar casos mínimos sem dados privados. Separar resultados esperados de falhas conhecidas.

**Aceite** — testes reproduzíveis para contrato dos guardas, comandos com `{files}`, planos ativos, merge e fast-forward. A execução de referência tem resultados registrados antes da mudança da biblioteca. Novos caminhos são cobertos por `groups_for_file` em `tests/run-tests.sh`.

## B2

### Centralizar raízes, caminhos e configuração

**Onde** — [lib.sh](../../plugins/kit/scripts/lib.sh#L261), [map-partition.sh](../../plugins/kit/scripts/map-partition.sh), [ui.sh](../../plugins/kit/scripts/ui.sh), [ui-capture.mjs](../../plugins/kit/scripts/ui-capture.mjs) e [verify-gate.sh](../../plugins/kit/scripts/verify-gate.sh).

Centralizar o acesso ao `.claude/kit.json` e aos caminhos de regras e estado. Documentar como os scripts Bash e o leitor Node recebem a mesma raiz resolvida. Preservar a seleção da configuração mais próxima para comandos, a composição das regras de domínio e o limite da pasta da sessão. Manter uma fonte editável de configuração.

**Aceite** — projeto simples, subpasta, worktree, pasta-mãe sem Git, repositórios filhos explícitos ou descobertos, configuração inválida, symlink e caminho com espaço e acento. Comparar com B1. Nenhum projeto existente precisa migrar ou duplicar `kit.json`.

## B3

### Separar decisão de política e resposta ao cliente

**Onde** — [guard-bash.sh](../../plugins/kit/scripts/guard-bash.sh), [guard-pwsh.sh](../../plugins/kit/scripts/guard-pwsh.sh), [guard-files.sh](../../plugins/kit/scripts/guard-files.sh), [lib.sh](../../plugins/kit/scripts/lib.sh#L877) e scripts de pós-edição.

Definir a entrada interna com cliente explícito, evento, sessão, turno opcional, diretório, interpretador quando conhecido e operação sobre comando ou caminhos. Separar as decisões de permitir que o cliente decida, pedir confirmação, negar ou informar erro. Manter funções de análise existentes. O adaptador Claude deve produzir as mesmas respostas e códigos da linha de base.

**Aceite** — testes distinguem código de processo e veredito, inclusive `deny` com saída 0. Comando malformado, jq ausente e erro interno conservam a proteção prevista. O mesmo núcleo pode examinar vários destinos sem terminar após o primeiro permitido. Não ativar hooks do Codex nesta fase.

## B4

### Isolar o estado de sessões simultâneas

**Onde** — [marcas do turno](../../plugins/kit/scripts/lib.sh#L974), [contexto](../../plugins/kit/scripts/session-context.sh), [snapshot](../../plugins/kit/scripts/pre-compact.sh), [gate](../../plugins/kit/scripts/verify-gate.sh), [avisos](../../plugins/kit/scripts/advise.sh), [captura](../../plugins/kit/scripts/ui-capture.mjs) e [notificações](../../plugins/kit/scripts/notify.sh).

Dividir o trabalho em entregas verificáveis. Registrar o subpasso exato se a sessão terminar antes do fechamento de B4.

1. Reproduzir a colisão de S01 usando turnos A e B na mesma árvore com um commit entre eles. Registrar base e horário separados por cliente, raiz física e sessão. Preservar a base de A durante correção e adiamento.
2. Isolar snapshot, avisos, capturas, início de notificação e cache do gate. Usar nomes seguros, escrita atômica e expiração. Definir o comportamento sem acesso de escrita ao diretório Git.
3. Proteger o consumo de `.claude/kit-skip` entre turnos. Preservar o uso individual existente e nunca consumir justificativa ambígua. A dispensa só vale para as regras previstas no contrato.

**Aceite** — A e B concluem em ordem inversa sem trocar bases, arquivos ou sinais de conclusão. O turno que falha não recebe notificação de sucesso. Testar IDs ausentes, snapshot antigo, encerramento interrompido, duas worktrees, correção após bloqueio e ação de subagente. A lógica de merge e fast-forward continua passando.

## B5

### Separar diagnóstico comum e integração do Claude

**Onde** — [setup.sh](../../plugins/kit/scripts/setup.sh), [inventory.sh](../../plugins/kit/scripts/inventory.sh), [merge-json.sh](../../plugins/kit/scripts/merge-json.sh), [templates](../../plugins/kit/templates/), [skills](../../plugins/kit/skills/) e [agentes](../../plugins/kit/agents/).

Separar a detecção de Git, Bash, jq, manifests de stack e interface das chamadas ao Claude, marketplaces, permissões, LSP e configurações privadas. Reservar `merge-json.sh` para JSON Claude. Identificar textos de qualidade e formatos comuns. Extrair cada texto quando o segundo consumidor existir. Preservar as chamadas próprias do cliente e os caminhos do pacote instalado.

**Aceite** — diagnóstico comum funciona sem o executável do Claude. O diagnóstico completo do Claude ainda detecta versão, sandbox e dependências. Adoção, reparo e cancelamento preservam arquivos manuais, locais e configurações de usuário. O consumo dos templates continua válido numa cópia isolada do plugin.

## B6

### Confirmar a compatibilidade após a extração

Executar a validação de [A8](01-claude-code.md#a8), comparar os resultados de B1, conferir a [matriz do CI](../../.github/workflows/tests.yml) e revisar o diff da fase. Verificar a instalação em cache e o uso de um projeto anterior à refatoração. Registrar no painel as mudanças deliberadas e os desvios descobertos.

**Aceite** — manter as 11 skills e os 10 agentes do Claude disponíveis, demonstrar isolamento de sessões e registrar os caminhos e formatos que o adaptador Codex consumirá. Nenhum novo catálogo precisa estar ativo.

## B7

### Fortalecer a qualidade das especificações, dos planos e das verificações

**Onde** — [spec](../../plugins/kit/skills/spec/), [plan](../../plugins/kit/skills/plan/), [execute](../../plugins/kit/skills/execute/), [spec-reviewer](../../plugins/kit/agents/spec-reviewer.md), [plan-reviewer](../../plugins/kit/agents/plan-reviewer.md), [testes de planos](../../tests/plan/) e [testes de revisão](../../tests/reviewers/).

**Objetivo** — detectar verificações que aprovam uma entrega mesmo quando ela viola o requisito. Reaproveitar as regras de revisão existentes e preservar a separação entre quem revisa o plano e quem executa os testes.

1. **B7.1 · Ambiguidades e contradições.** Na SPEC, confrontar escopo, decisões, dependências, casos de borda e critérios de aceite. Quando duas leituras mudarem o resultado, mostrar o caso concreto e registrar a decisão antes de planejar.
2. **B7.2 · Rastreabilidade.** Ligar cada requisito obrigatório da SPEC a uma condição verificável em `must_haves.truths`, à tarefa do PLAN, à verificação e à evidência esperada. Na execução, registrar a evidência obtida ou a pendência.
3. **B7.3 · Casos positivos e negativos.** Para cada verificação automatizada de aceite obrigatório, prever um caso válido e ao menos uma violação representativa. Registrar entrada, resultado esperado e resultado observado. Quando a avaliação for humana, definir o que observar, quem decide e como documentar a decisão.
4. **B7.4 · Falsos positivos.** Propor ao `plan-reviewer` a regra **M11 (MAJOR) — Verificação insuficiente**. Se o comando puder aprovar uma violação do requisito, citar o requisito, apresentar um contraexemplo e pedir o teste negativo correspondente.
5. **B7.5 · Revisão adversarial.** O revisor independente procura uma forma de satisfazer a checagem sem cumprir o aceite. O executor reproduz o contraexemplo em ambiente isolado, confirma a falha pelo motivo esperado e repete os dois casos após a correção. Manter o revisor em modo de leitura.
6. **B7.6 · Regressões.** Criar exemplos mínimos e anônimos a partir de falhas reais. Um verificador de estado deve rejeitar um cartão aberto ou sem evidência antes de simular sua conclusão. Um verificador de links deve rejeitar tanto a ausência de um link obrigatório quanto um destino quebrado em documento gerado. Incluir as versões válidas de ambos os exemplos.
7. **B7.7 · Paridade entre clientes.** Registrar os casos e os vereditos de referência no Claude Code. Repetir a revisão no Codex em [C4](03-codex.md#c4) e a execução nos dois sentidos em [C10](03-codex.md#c10). Registrar divergências e distinguir simulação de sessão real.

**Aceite** — demonstrar que os verificadores insuficientes deixam passar os contraexemplos de B7.6, que a revisão identifica a lacuna e que as versões corrigidas aceitam os casos válidos e rejeitam cada violação pelo motivo previsto. Vincular os resultados aos requisitos no painel. A comparação com o Codex fica pendente em C4 e C10 até haver integração.

**Saída da fase** — concluir B6 e B7 antes de iniciar [C1](03-codex.md#c1). Levar para a fase 3 os casos reproduzíveis, os resultados do Claude e as verificações de paridade pendentes.
