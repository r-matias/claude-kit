# Fase 3 · Integrar e validar o Codex

[Andamento e histórico](../andamento.md#quadro-de-execução) · [Fase 2](02-nucleo.md) · [Matriz de skills e papéis](../plano-claude-code-codex.md#skills-e-agentes) · [Eventos](../plano-claude-code-codex.md#tradução-dos-eventos)

**Entrada** — [B6](02-nucleo.md#b6) aceito. Esta fase implementa as etapas técnicas 2 a 7 para o Codex CLI local. Os caminhos novos são propostos. As provas em perfil temporário de S01 servem de referência, sem antecipar o aceite de qualquer item.

Seguir C1 a C12 na ordem do painel. C5 e C6 são bloqueadores para anunciar proteção no Codex. O estado atual e as evidências de execução ficam no [painel](../andamento.md).

## C1

### Gerar pacote e catálogo separados

**Etapa técnica 2.** Confirmar nomes e layout da [proposta de distribuição](../plano-claude-code-codex.md#dois-pacotes-gerados-a-partir-de-conteúdo-comum). Criar `tools/build-kit.mjs`, `.agents/plugins/marketplace.json` e `plugins/kit-codex/plugin.json`. Usar lista explícita de entradas e gerar somente o diagnóstico no primeiro pacote. Preservar o [catálogo Claude](../../.claude-plugin/marketplace.json) e a versão independente do `ts-lsp`.

**Aceite** — duas montagens limpas idênticas, sem caminhos externos ao pacote, dados locais ou hooks ativos. Falhar em CI se a saída versionada divergir da geração. Garantir que o pacote mínimo não herde `hooks/hooks.json` do Claude. Registrar quais arquivos são fonte e quais são gerados.

## C2

### Instalar o piloto e validar o diagnóstico

Criar a skill `kit-setup`, com `SKILL.md` e `agents/openai.yaml`, e a primeira verificação em `tests/codex/`. Seguir o [piloto isolado](../plano-claude-code-codex.md#piloto-e-reversão). Conferir o identificador real oferecido pelo menu de skills, sem exigir executável do Claude.

**Aceite** — o catálogo correto é selecionado mesmo quando os dois coexistem. A skill só executa por chamada explícita, funciona a partir do cache com espaços no caminho e não escreve no projeto. Registrar versão, dependências, limitações de plataforma e ausência de guardas no piloto.

## C3

### Adotar um projeto sem executar comandos desconhecidos

**Etapa técnica 3.** Adaptar [init](../../plugins/kit/skills/init/), [inventário](../../plugins/kit/scripts/inventory.sh) e diagnóstico de B5. Distinguir contrato já existente de adesão do novo cliente. Inventariar `AGENTS.md`, overrides, skills, agentes, TOML e hooks preexistentes. Mostrar prévia e preservar o conteúdo do usuário. Implementar o [controle de confiança por raiz](../plano-claude-code-codex.md#projeto-consumidor-e-migração) antes de habilitar execução automática.

**Aceite** — cobrir pasta vazia, projeto Claude, projeto só com Codex, raiz com filhos, cancelamento e segunda execução sem diff. Nenhum comando automático do checkout roda antes da adesão ou após alteração da configuração até nova revisão. Não instalar LSP Claude no Codex. Demonstrar com cópia de [tests/adopt](../../tests/adopt/).

## C4

### Criar perfis de revisão e adaptar o planejamento

Usar os [papéis de origem](../../plugins/kit/agents/) e os fluxos de [spec](../../plugins/kit/skills/spec/), [epic](../../plugins/kit/skills/epic/) e [plan](../../plugins/kit/skills/plan/). Adaptar perguntas, argumentos, recursos relativos e decisões manuais. Gerar instruções de papéis no pacote e oferecer perfis TOML de projeto sem sobrescrever edições locais. Verificar a independência de `spec-reviewer` e `plan-reviewer` e o acesso real aos arquivos.

**Aceite** — iniciar uma SPEC no Claude e planejá-la no Codex, depois inverter. Verificar divisão de épicos, limites e lacunas de produto com [tests/plan](../../tests/plan/) e [tests/reviewers](../../tests/reviewers/). Sem revisor independente, registrar pendência explícita e preservar o ponto de retomada.

## C5

### Proteger comandos de shell

**Etapa técnica 4.** Usar o contrato de B3 e o [caso de confirmação](../plano-claude-code-codex.md#dois-bloqueadores-com-testes-objetivos). Identificar o shell efetivo, testar Git Bash e PowerShell, mapear `deny` e converter `ask` em negação quando a confirmação nativa não for garantida. Separar as permissões do ambiente das regras aplicadas pelo plugin.

**Aceite** — comando comum segue a política normal do cliente. Uma operação com `ask` não passa silenciosamente. Testar parser inválido, JSON com saída 0, dependência ausente, timeout, caminhos Windows e hooks pendentes de confiança. Relatar falhas do próprio cliente que o adaptador não consegue bloquear. Exercitar os seis grupos individualmente e documentar cobertura parcial.

## C6

### Proteger patches e processar o lote alterado

Implementar um adaptador para `apply_patch` a partir de `tool_input.command`. Reutilizar [a política de escrita](../../plugins/kit/scripts/lib.sh#L761) e o pós-processamento aprovado em A6. Introduzir casos em `tests/codex/` com resultado esperado em disco e na resposta do hook.

**Aceite** — conferir criação, atualização, remoção, movimento com origem e destino, patch inválido, lote misto, links, caixa, CRLF e acentos. Quando um destino for protegido, nenhum arquivo do lote muda. Quando aprovado, cada destino existente é processado uma vez e os avisos apontam para o conteúdo final. Confirmar o efeito na CLI real, incluindo hooks autorizados e desativados.

## C7

### Integrar o ciclo de vida da sessão

**Etapa técnica 5.** Adaptar [contexto](../../plugins/kit/scripts/session-context.sh), [compactação](../../plugins/kit/scripts/pre-compact.sh), [gate](../../plugins/kit/scripts/verify-gate.sh) e [notificações](../../plugins/kit/scripts/notify.sh). Usar a separação de estado de B4. Conferir quais eventos são de fato emitidos pelo cliente. Aguardar as tarefas de escrita antes da verificação final.

**Aceite** — plano ativo e snapshot corretos após retomada, preservação de base após continuação, verificação de arquivo commitado durante o turno, merge e fast-forward. Testar falha seguida de correção e de segunda falha, dispensa justificada, cancelamento e concorrência. Sem loop ou confirmação de sucesso indevida. Usar `KIT_NOTIFY_DRY_RUN=1`. Registrar a limitação das notificações de espera.

## C8

### Adaptar mapa, divergências e diagnóstico de bugs

**Etapa técnica 6.** Portar [map](../../plugins/kit/skills/map/), [drift](../../plugins/kit/skills/drift/), [hunt](../../plugins/kit/skills/hunt/) e [fix](../../plugins/kit/skills/fix/). Incluir `mapper`, `map-verifier`, `drift-checker`, `investigator`, `test-writer` e `code-reviewer`. Respeitar limites de concorrência e execução em série.

**Aceite** — mapa incremental preserva trechos manuais, revisões independentes conferem evidências, drift ignora planos abertos salvo alvo explícito, hunt não edita e fix demonstra falha antes da correção. Medir efeitos com os projetos de [reviewers](../../tests/reviewers/) e testes de regressão do mapa.

## C9

### Adaptar design e revisão visual

Integrar [design](../../plugins/kit/skills/design/), [regras de execução visual](../../plugins/kit/skills/execute/ui.md), [revisor de UI](../../plugins/kit/agents/ui-reviewer.md) e capturas dos scripts de UI. Resolver regras por arquivo e área explicitamente. Testar usando [tests/ui](../../tests/ui/).

**Aceite** — as amostras não alteram código de produção, a direção de área vence a geral e as imagens chegam ao revisor quando suportadas. Diferenciar captura completa, indisponível e incompleta. Testar sem navegador e sem acesso à porta local. Registrar limitações sem atribuir aprovação visual inexistente.

## C10

### Executar e retomar planos entre clientes

Portar [execute](../../plugins/kit/skills/execute/) e `security-reviewer`. Preservar [as bases das waves](../../plugins/kit/scripts/wave-base.sh), evidências por tarefa, tarefas disjuntas e sequência quando há arquivos compartilhados. Aceitar planos anteriores com nomes Claude. Se o cliente não permitir subagentes, salvar o ponto de revisão independente pendente.

**Aceite** — usando [tests/execute](../../tests/execute/), iniciar no Claude, interromper após uma wave e retomar no Codex. Repetir em sentido inverso. Conferir dados já modificados, arquivos novos, múltiplos repositórios e retomada sem repetir caixas concluídas. Validar F1 a F3 e F4 com smoke configurado. Conferir as 11 skills, as seis manuais e os dez papéis contra a matriz de referência.

## C11

### Testar plataformas, atualização e reversão

**Etapa técnica 7.** Ampliar [CI](../../.github/workflows/tests.yml) e `tests/codex/`. Separar testes determinísticos, sessões reais e casos que dependem de ambiente gráfico. Validar Linux, macOS com Bash 3.2 e Windows com Git Bash e PowerShell. Identificar versões das CLIs e revisar a confiança dos hooks depois da atualização.

**Aceite** — instalação limpa, atualização de versão anterior, instalação simultânea, remoção do piloto e recomposição da versão anterior do núcleo. Não duplicar hooks nem remover configuração compartilhada. O Claude continua funcionando. Registrar limitações por sistema, inclusive quando não for possível executar um ensaio.

## C12

### Encerrar a implementação e documentar a entrega

Atualizar [README](../../README.md), [referência](../reference.md), [decisões](../design.md), [contribuição](../../CONTRIBUTING.md) e [changelog](../../CHANGELOG.md). Comparar o inventário inicial com a implementação final. Registrar uma matriz por cliente e plataforma com versão, funcionalidade, estado comprovado, evidência e limitações. Incluir instalação, diagnóstico, atualização e reversão.

**Aceite** — não restam bloqueadores de edição ou confirmação sem tratamento declarado. A matriz deixa claro o que está disponível, parcial ou pendente. Fechar o [painel](../andamento.md) com as provas de C11, o estado real da distribuição, eventuais riscos aceitos e próximos passos. Se a versão estiver validada localmente e ainda sem publicação, registrar essa distinção.
