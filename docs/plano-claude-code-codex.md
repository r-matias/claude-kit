# Plano de suporte do kit a Claude Code e Codex

**Análise de 30/12/2026** · Revisão `3ee41d4` · `kit` 0.10.16 · `ts-lsp` 0.1.1
**Para retomar** — Consulte o [andamento por fase, o próximo item e as evidências](andamento.md). Este documento reúne o diagnóstico da revisão inicial e as propostas técnicas.

[Ajustes no Claude Code](#ajustes-no-claude-code) · [Inventário](#inventário-e-destino-dos-arquivos) · [Arquitetura](#arquitetura-proposta) · [Hooks](#tradução-dos-eventos) · [Skills e agentes](#skills-e-agentes) · [Etapas e aceite](#sequência-de-implementação-e-aceite)

## Decisão recomendada

Manter `kit@claude-kit` funcionando como hoje no Claude Code e gerar um segundo pacote, `kit@stack-kit`, para o Codex CLI local. Os dois devem usar a mesma implementação das regras, o mesmo contrato de projeto e os mesmos documentos de trabalho. Cada cliente precisa de entradas próprias para instalação, skills, permissões, agentes e eventos.

**O pacote atual já instala no Codex CLI 0.180.0, mas há duas lacunas que impedem recomendar seu uso direto.** O guarda de arquivos ignora o formato de edição do Codex e o guarda de comandos pode devolver um pedido de confirmação que o Codex não atende. Corrigir e provar esses dois comportamentos antes de anunciar guardas no Codex.

O primeiro marco é abrir um projeto existente no Codex, consultar o diagnóstico e continuar uma SPEC iniciada no Claude Code. O marco de suporte completo exige também executar o plano, obter revisão independente, proteger edições e verificar o turno em ambos. O `ts-lsp` permanece disponível no Claude Code. A seção de distribuição explica essa diferença.

## Evidência da análise

Foram inventariados os 211 arquivos rastreados e 21 arquivos locais presentes antes deste documento, excluindo `.git/`. A varredura incluiu conteúdo, referências entre arquivos, formatos e pontos de integração. O código de execução, os manifestos e as instruções das skills orientam as conclusões. Aditivos, configurações locais e planos anteriores servem como histórico e não são dependências do pacote.

| Verificação no Windows | Resultado observado | O que ainda falta provar |
| --- | --- | --- |
| Claude Code 2.1.357, `plugin validate --strict --json` | Marketplace e ambos os plugins passaram. O `kit` expõe 11 skills, 10 agentes e 10 chamadas em 7 eventos. | Execução das permissões, hooks e agentes nas versões suportadas. |
| Validação com `--profile directory` | Ambos os plugins retornaram código 1 por `LICENSE_MISSING`. `ICON_MISSING` foi aviso. | Só afeta a eventual submissão ao diretório oficial. O marketplace próprio passou na validação normal. |
| Leitura dos JSON e dos 21 cabeçalhos YAML das skills e agentes | JSON válidos. PyYAML 6.0.3 rejeitou apenas `setup/SKILL.md`. | Verificar metadados efetivos após corrigir a descrição. |
| Codex CLI 0.180.0, `CODEX_HOME` temporário | O catálogo atual listou `kit` e `ts-lsp`. O `kit` instalou e apareceu habilitado. | Descoberta de cada skill, confiança nos hooks e execução real. Listagem não prova suporte ao LSP. |
| Catálogo experimental separado | Um pacote mínimo com `plugin.json` na raiz e `.agents/plugins/marketplace.json` instalou como `kit@stack-kit`. Com os dois catálogos presentes, a CLI selecionou `stack-kit`. | Testar o pacote gerado completo, atualização pelo Git e instalações antigas. |
| Entradas simuladas enviadas por stdin aos guardas | `Write` em `.env` devolveu `deny`. `apply_patch` para adicionar o mesmo arquivo saiu 0 sem resposta. O texto de um `git restore` simples produziu `ask`. | Teste de ponta a ponta no cliente. Nenhuma dessas operações simuladas foi executada. |
| Dois `UserPromptSubmit` em um repositório temporário | A marca `kit-turn-head` da sessão A foi substituída pela de B. | Confirmar a correção com commits entre os turnos, compactação e ambos os clientes abertos. |
| `bash tests/run-tests.sh --changed` | 31 checagens passaram fora da sandbox. Dentro dela, 30 passaram e o teste do teto de memória falhou por acesso negado a `Get-CimInstance`. | A suíte completa fica para a implementação. Incluir no diagnóstico Windows a disponibilidade de medição da memória. |

Os testes de instalação usaram perfis temporários sem confiar nos hooks. As instalações de teste foram removidas. Não houve sessões com modelos, push, envio de notificações ou alterações em projetos consumidores.

## Ajustes no Claude Code

### Corrigir antes de compartilhar os arquivos

1. **Preservar os metadados de `setup`.** Em [setup/SKILL.md, linha 3](../plugins/kit/skills/setup/SKILL.md#L3), o trecho `Só verifica: não grava` está em um valor YAML sem aspas. O analisador padrão falhou no segundo sinal de dois-pontos. Usar uma string entre aspas ou bloco `>-`. A [Anthropic documenta que um cabeçalho inválido pode carregar sem os campos](https://code.claude.com/docs/en/skills#troubleshooting). A listagem da skill pelo validador não prova que o cliente preservou `disable-model-invocation` e `allowed-tools`. Testar os valores lidos e a invocação explícita.
2. **Corrigir as permissões por caminho.** [map](../plugins/kit/skills/map/SKILL.md#L6) e [drift](../plugins/kit/skills/drift/SKILL.md#L6) repetem cada `Edit(caminho)` como `Write(caminho)`. Segundo a [referência de permissões](https://code.claude.com/docs/en/permissions), a regra por caminho que cobre criação e edição é `Edit`. Remover as duplicatas `Write(...)`, manter os `Edit(...)` estreitos e atualizar [a asserção que exige a dupla](../tests/run-tests.sh#L3131). Verificar criação, atualização e um destino fora da lista em modo padrão. **Manter `Write` nos matchers de hooks**, onde é um nome de ferramenta válido. `MultiEdit` é legado.
3. **Alinhar a promessa de confirmação de push.** O [README](../README.md#L66) e o [grupo push](../plugins/kit/templates/project-permissions.json#L31) dizem que todo push pede confirmação. A única regra do grupo é `Bash(git push *)`. O guarda PowerShell não emitiu decisão para o texto `git push` comum. A [ferramenta PowerShell tem regras próprias](https://code.claude.com/docs/en/permissions#powershell). Limitar a descrição ao Bash ou propor também `PowerShell(git push *)` quando a ferramenta estiver habilitada. Testar os dois modos com remoto local descartável, inclusive o grupo que nega PowerShell. Distinguir confirmação do kit de uma pergunta normal do cliente. **Resolvido em [S06](andamento.md#s06)**, pelo guarda e sem regra `PowerShell(...)`.

### Cobertura e manutenção

- **Comandos ao carregar skills.** Há 12 comandos Git injetados em `init`, `map`, `execute`, `fix` e `hunt`. A [Anthropic separa PreSkillShellCommand de PreToolUse](https://code.claude.com/docs/en/hooks#preskillshellcommand) desde 2.1.332. Hoje os guardas de `PreToolUse` não inspecionam essa etapa. Os 12 usos atuais consultam estado. Manter o mínimo 2.1.295 por enquanto, documentar o limite e testar em CI que só entram consultas conhecidas. Para inspecionar também comandos injetados de outras skills, avaliar elevar o mínimo e registrar `PreSkillShellCommand` síncrono para Bash e PowerShell com tratamento de falha. Medir impacto fora do kit antes de ativar.
- **Reduzir pré-aprovações.** [execute](../plugins/kit/skills/execute/SKILL.md#L6) libera `Bash(git branch *)` para uma consulta de branch. Restringir à forma necessária e conferir os comandos compostos de carregamento. `init` inclui instalações globais no cabeçalho. Separar a proposta da execução confirmada. [allowed-tools concede permissão temporária](https://code.claude.com/docs/en/skills), sem impedir chamadas a outras ferramentas. Repetir os testes de leitura de recursos do plugin já descritos em [design.md](design.md#L72).
- **Ordenar o pós-processamento se o aviso depender do resultado formatado.** [hooks.json](../plugins/kit/hooks/hooks.json) registra `format.sh` e `advise.sh` lado a lado. [Hooks correspondentes rodam em paralelo](https://code.claude.com/docs/en/hooks). O aviso de `diff_deny` pode ler outra versão da linha. Propor um único manipulador que formate, releia, agregue avisos e preserve o erro de formatação. É um risco de concorrência identificado em código, sem reprodução ao vivo.
- **Manter o que está correto.** O mínimo 2.1.295 cobre [onFailure para os guardas de comando](https://code.claude.com/docs/en/hooks#block-the-action-when-a-hook-fails). Esse campo não controla `Stop`. Manter a segunda verificação com `stop_hook_active`. Preservar `shell: "bash"` no Claude para Windows e os agentes sem `hooks`, `mcpServers` ou `permissionMode`, campos ignorados em [subagentes de plugins](https://code.claude.com/docs/en/sub-agents). O [manifesto LSP](../plugins/ts-lsp/.claude-plugin/plugin.json) usa campos previstos na [referência da Anthropic](https://code.claude.com/docs/en/plugins/manifest-reference#lspservers).
- **Publicação opcional.** Se houver intenção de submeter ao diretório da Anthropic, decidir a licença com o responsável pelo repositório e preparar ícones. Não escolher uma licença automaticamente. Manter `--profile directory` separado da validação do marketplace próprio.
- **Limite do LSP no Windows.** Se a consulta de processos falhar, [guard.mjs](../plugins/ts-lsp/scripts/guard.mjs#L39) avisa pelo stderr e deixa de aplicar o teto da árvore enquanto não puder medir. O limite de heap do tsserver continua configurado separadamente. Documentar a diferença e testar o aviso com medição indisponível.

## Inventário e destino dos arquivos

Os 61 arquivos distribuídos em [plugins/](../plugins/) se dividem em 59 do `kit` e 2 do `ts-lsp`. Os caminhos abaixo são relativos a `plugins/kit/`, salvo indicação contrária.

| Arquivos | Função atual e trabalho necessário |
| --- | --- |
| `.claude-plugin/plugin.json`, `hooks/hooks.json` | Preservar identidade e eventos Claude. Gerar manifesto e tabela de eventos próprios do Codex. |
| `scripts/lib.sh` | Centraliza raízes, globs, normalização, regras, execução, estado Git, merge, avisos e versões. Separar funções de política das entradas e respostas de cada cliente. |
| `scripts/guard-bash.sh`, `guard-pwsh.sh`, `guard-files.sh` | Reaproveitar análise dos comandos e proteção de caminhos. Acrescentar tradução de decisões e leitura de patches com vários arquivos. |
| `scripts/format.sh`, `advise.sh`, `verify-gate.sh` | Manter formatter por arquivo, avisos por sessão e verificação por repositório. Adaptar entrada em lote, concorrência e continuação de turno. |
| `scripts/session-context.sh`, `pre-compact.sh`, `notify.sh` | Preservar planos, contexto, snapshot e sinal de conclusão. Parametrizar textos, eventos e armazenamento por sessão. |
| `scripts/setup.sh`, `inventory.sh`, `merge-json.sh` | Separar diagnóstico comum, inventário de cada cliente e instalação. O merge aditivo JSON com prévia e backup continua exclusivo dos settings Claude. |
| `scripts/map-partition.sh`, `wave-base.sh` | Manter divisão do código e árvores Git com índice temporário. Excluir configurações Codex e artefatos gerados do mapa. Verificar escrita permitida nos metadados Git. |
| `scripts/ui.sh`, `ui-capture.mjs`, `ui-probe.js` | Reutilizar detecção, captura Chromium e medições. Rever caminhos fixos de regras, saída, leitura de fontes e execução de `ui.dev`. |
| `templates/kit.example.json`, `ui-markers.txt` | Fonte do contrato compartilhado e da detecção de interface. Testar exemplos nos dois clientes. |
| `templates/CLAUDE.project.md`, `kit-ui.rule.md`, `kit-design.rule.md` | Gerar equivalente curto para `AGENTS.md` e índice explícito para ler regras por área. Preservar os marcadores de propriedade existentes. |
| `templates/project-settings.json`, `project-permissions.json`, `lsp-plugins.txt` | Recursos do Claude. A lista de linguagens pode alimentar o diagnóstico do Codex sem instalar plugins Claude. |
| `skills/` e `agents/` | 11 entradas, 10 documentos de apoio e 10 papéis detalhados adiante. Compartilhar o conteúdo que define resultado e qualidade. |
| `../ts-lsp/.claude-plugin/plugin.json` e `../ts-lsp/scripts/guard.mjs` | Plugin independente. Node inicia o servidor via stdio, limita o heap configurado a 3072 MB e monitora a árvore a cada 30 s com limite padrão de 6144 MB. Testar separadamente. |

Na raiz, preservar [.claude-plugin/marketplace.json](../.claude-plugin/marketplace.json), finais de linha de [.gitattributes](../.gitattributes) e exclusões de [.gitignore](../.gitignore). A entrega futura também altera [README](../README.md), [referência](reference.md), [decisões](design.md), [contribuição](../CONTRIBUTING.md), [histórico](../CHANGELOG.md), testes e [CI](../.github/workflows/tests.yml). Os 21 arquivos locais incluem instruções e estado da máquina, histórico de adoção, estrutura e aditivos, SPECs e PLANs de merge e fast-forward. Não empacotar nenhum deles nem copiar configurações pessoais como padrão.

## Arquitetura proposta

### Dois pacotes gerados a partir de conteúdo comum

Usar o [formato portátil recomendado pela OpenAI](https://developers.openai.com/plugins/build/plugins) para o pacote novo. O [catálogo do Claude](https://code.claude.com/docs/en/plugins/create-marketplace) e os caminhos de instalação existentes ficam estáveis. O motivo para separar os diretórios é que ambos os clientes descobrem `skills/` e `hooks/hooks.json`, mas interpretam partes do conteúdo de maneiras diferentes.

```text
.claude-plugin/marketplace.json      catálogo atual
.agents/plugins/marketplace.json     catálogo Codex proposto
plugins/kit/                         pacote Claude e fonte inicial dos scripts
plugins/ts-lsp/                      pacote Claude independente
kit-src/                             textos comuns e variantes por cliente
tools/build-kit.mjs                  montagem e conferência reproduzíveis
plugins/kit-codex/                   saída versionada para instalação por Git
  plugin.json
  hooks/hooks.json
  scripts/
  templates/
  skills/kit-setup/SKILL.md
  skills/kit-setup/agents/openai.yaml
  roles/
```

1. Começar com os scripts em `plugins/kit/scripts/` como fonte única. O gerador copia os arquivos necessários e as dependências relativas para o pacote Codex. Extrair para `kit-src/` apenas textos comuns que já tenham dois consumidores. Gerar as entradas Claude nos caminhos atuais à medida que forem extraídas. Evitar substituições cegas de nomes em Markdown, exemplos de comandos, dados ou regras.
2. Cada pacote deve funcionar quando copiado sozinho para o cache. Usar uma lista explícita de arquivos, sem links simbólicos externos, caminhos para o checkout original ou leitura de `../../plugins/kit` em execução. Recursos citados pelas skills partem da pasta do `SKILL.md` instalado. Variáveis de ambiente dos hooks só são garantidas dentro dos hooks.
3. Versionar a saída gerada para o catálogo Git conseguir instalá-la sem build local. A CI gera em uma pasta limpa e compara conteúdo, versão, caminhos, permissões e arquivos órfãos. Node para a montagem é uma dependência de desenvolvimento proposta. Preservar a base atual de Bash 3.2, Git e jq em execução, com Node/Chromium para UI. Avaliar outra dependência apenas se o analisador de patches exigir.
4. Publicar somente `kit` no novo catálogo. Não encontrei um equivalente documentado de `lspServers` no [formato de plugins da OpenAI](https://developers.openai.com/plugins/build/plugins#plugin-structure). No Codex, mostrar a disponibilidade do servidor e usar `typecheck` quando configurado. Nenhum dos dois substitui a navegação LSP. Uma ponte via MCP seria um projeto separado. Plugins com hooks estão fora do [diretório público da OpenAI](https://developers.openai.com/plugins/build/plugins#bundled-mcp-servers-and-lifecycle-hooks). O alvo desta proposta é instalação local ou por Git.

Exemplo para `.agents/plugins/marketplace.json`, com os nomes usados no ensaio local.

```json
{
  "name": "stack-kit",
  "interface": { "displayName": "Stack Kit" },
  "plugins": [{
    "name": "kit",
    "source": { "source": "local", "path": "./plugins/kit-codex" },
    "policy": { "installation": "AVAILABLE", "authentication": "ON_INSTALL" },
    "category": "Productivity"
  }]
}
```

Exemplo de `plugins/kit-codex/plugin.json`. A versão no exemplo identifica a base ensaiada. O gerador deve usar a versão da entrega.

```json
{
  "$schema": "https://agent-plugins.org/schemas/1.0.0/plugin.schema.json",
  "name": "kit",
  "version": "0.10.16",
  "description": "Fluxos, revisores e guardas independentes de stack",
  "extensions": { "com.openai": { "hooks": "./hooks/hooks.json" } }
}
```

O campo explícito `hooks` substitui a descoberta padrão. Não duplicar a declaração em `.codex/hooks.json`, `config.toml` ou `.codex-plugin/plugin.json`. O [Codex pode executar duas vezes o mesmo hook registrado em fontes distintas](https://learn.chatgpt.com/docs/hooks).

### Projeto consumidor e migração

**Manter `.claude/kit.json` como contrato único na primeira versão.** Há 80 referências literais em 28 arquivos dos plugins. Manter o caminho permite alternar de cliente sem migrar projetos. Um projeto só com Codex poderá ter esse arquivo sem instalar o Claude Code. Explicar essa escolha na confirmação de `init`. Centralizar a resolução dos caminhos para permitir uma mudança futura sem manter dois JSON editáveis.

| Recurso | Como os clientes compartilham o projeto |
| --- | --- |
| Comandos, globs e regras | Ler o mesmo `kit.json`. Respeitar `repos`, descoberta dos filhos, configuração mais próxima para comandos e regras de domínio dos ancestrais. Preservar comandos em texto ou objeto, `{files}`, `source_globs` e `verify_on_stop`. |
| Instruções | Claude usa `CLAUDE.md` e `.claude/rules/`. Codex usa [AGENTS.md e AGENTS.override.md](https://learn.chatgpt.com/docs/agent-configuration/agents-md) na cadeia da raiz ao diretório atual. Criar um `AGENTS.md` curto só se ausente e aprovado. Se já existir, apresentar a integração sugerida e preservar o arquivo. Respeitar overrides e o orçamento padrão de 32 KiB. |
| UI e mapa | Reutilizar `.claude/rules/kit-ui.md`, `kit-design*.md`, `map-*.md` e `kit-codemap*.md` como arquivos de dados no Codex. Resolver `paths` explicitamente por arquivo alvo nas skills e antes da edição. Priorizar direção da área sobre a geral. Preservar blocos manuais e cabeçalhos. Não presumir carregamento automático dessas regras pelo Codex. |
| Trabalho durável | Manter `docs/specs/`, `docs/codemap.md`, `EPIC.md`, `DESIGN.md`, `amostra.html`, `SPEC.md`, `PLAN.md` e `DRIFT.md`. Aceitar planos antigos com nomes `kit:...` e converter o papel na hora da execução. Não reescrever o histórico. |
| Instalação | `setup` só lê. `init` detecta do zero, novo, adoção, reparo e vários repositórios. Detectar separadamente se o contrato existe e se o cliente está configurado. Um `kit.json` existente pode exigir primeira adoção do Codex. Mostrar prévia única com efeitos por cliente, conflitos, instalações e arquivos. Segunda execução sem mudanças deve resultar em diff vazio. |
| Configuração privada | Inventariar nomes e escopos de `.codex/config.toml`, `.codex/hooks.json`, `.codex/agents/`, `.agents/skills/` e arquivos de instruções. Preservar TOML, MCP, hooks, preferências globais, configurações locais e regras do usuário. Nunca executar `merge-json.sh` sobre TOML. Não gravar credenciais no inventário. |

**Confiança no projeto.** [lib.sh](../plugins/kit/scripts/lib.sh#L870) executa comandos configurados com Bash. Também há execução em `format.sh`, `verify-gate.sh` e `ui-capture.mjs`. Confiar no script do plugin não revisa os comandos futuros de cada checkout. Na integração Codex, exigir adesão local por raiz antes de rodar comandos automáticos, inclusive de filhos. Mostrar comandos e registrar localmente, fora do repositório, a raiz física e a assinatura da configuração aprovada. Se a configuração mudar, suspender essas execuções, indicar verificação pendente e mostrar a diferença. Rever também scripts do projeto chamados indiretamente. Não considerar o arquivo versionado uma autorização. Manter a proteção de caminhos independente da execução dos comandos.

**Estado simultâneo.** [lib.sh](../plugins/kit/scripts/lib.sh#L974) grava um único `kit-turn-head` por diretório Git. O mesmo problema afeta `.claude/state/turn-start`, `kit-snapshot.md` e capturas de mesmo nome. Separar por cliente, raiz física ou worktree e sessão. Diferenciar o turno lógico quando necessário. Usar escrita atômica, expiração e identificadores seguros para nomes de arquivo. Para cache de verificação, incluir cliente e conjunto de comandos aprovados ou desativar o compartilhamento. Se faltar escrita em `.git`, usar armazenamento local do cliente e sinalizar a ausência da base. Não solicitar acesso amplo por conveniência.

Preservar `.claude/kit-skip` para uso individual. Em sessões simultâneas, vincular a justificativa ao turno e consumi-la de forma exclusiva após sucesso, com registro de origem. Em caso ambíguo, recusar a dispensa. Ela só libera `coupled_changes` e `diff_deny`. Nunca libera falha de comando ou `key_parity`. Manter o log de adoção existente. Isolar o estado não impede que os dois clientes editem o mesmo arquivo ou vejam alterações alheias no diff. Recomendar worktrees distintos para alterações simultâneas.

## Tradução dos eventos

Contratos de referência da [Anthropic](https://code.claude.com/docs/en/hooks) e do [Codex](https://learn.chatgpt.com/docs/hooks). Usar adaptadores pequenos na entrada e na saída. O código comum recebe diretório, sessão, turno quando disponível, tipo de operação e um comando ou uma lista de caminhos. O cliente é definido pelo ponto de entrada do pacote. O Codex também exporta `CLAUDE_PLUGIN_ROOT` por compatibilidade, portanto essa variável não identifica o cliente.

| Evento atual | Comportamento proposto no Codex |
| --- | --- |
| `PreToolUse` de Bash e PowerShell | O Codex identifica chamadas de shell, inclusive `exec_command`, como `Bash`. Ler `tool_input.command`. Identificar o interpretador efetivo com evidência do ambiente validado. Onde for ambíguo, testar ambas as políticas e reter a decisão mais restritiva, ou marcar a plataforma como parcial. Não presumir Bash em Windows. |
| `PreToolUse` de edição | Registrar `^apply_patch$` uma vez. Os aliases `Edit` e `Write` podem casar, mas a entrada continua sendo `apply_patch` com `tool_input.command`. Aplicar a política abaixo a todos os caminhos antes de qualquer mudança. |
| `PostToolUse` de edição | Extrair o mesmo lote, selecionar destinos existentes afetados pela operação concluída, deduplicar e formatar. Em seguida ler as linhas finais e agregar avisos em `hookSpecificOutput.additionalContext`. Informar falhas com o arquivo correspondente. O pós-processamento não desfaz a edição. |
| `SessionStart` | Manter `startup`, `resume`, `clear`, `compact` e `fork`. Adaptar o diagnóstico para não chamar `claude --version`. Repor apenas snapshot da sessão certa. Exibir até três planos ativos e pendências do mais recente. |
| `UserPromptSubmit` | Registrar HEAD e início do turno antes de qualquer alteração mesmo com `inject_plan_on_prompt: false`. Testar se a continuação solicitada por `Stop` dispara nova entrada. Preservar a base original até o encerramento lógico. |
| `PreCompact` | Gravar snapshot isolado e testar restauração em `SessionStart` com `source=compact`. Considerar `PostCompact` só se o cliente precisar, sem duplicar contexto. |
| `Stop` | Manter comandos, paridade de chaves, mudanças acopladas, proibições em linhas novas, merge e fast-forward. Na primeira falha, devolver `decision: "block"` com `reason` ou saída 2 com motivo em stderr. Persistindo a falha com `stop_hook_active`, encerrar com `systemMessage` e sem sinal de sucesso. |
| `Notification` | Fora da lista documentada de eventos Codex. Manter notificações de espera completas no Claude. No Codex, `PermissionRequest` só observa pedidos de aprovação que o cliente já faria. Não cobre espera ociosa. Preservar `notify.done` após verificação aprovada, com identificação correta do cliente e push desligado por padrão. |

O campo Claude `background_tasks` usado em [verify-gate.sh](../plugins/kit/scripts/verify-gate.sh#L39) não consta do contrato de `Stop` do Codex. A skill coordenadora deve aguardar todos os trabalhos de escrita antes da verificação. Não ligar o gate inteiro a `SubagentStop`. Testar cancelamento, falta de resultado e subagentes que compartilham `session_id` com a conversa principal.

### Dois bloqueadores com testes objetivos

**1. Edições em lote.** [guard-files.sh](../plugins/kit/scripts/guard-files.sh#L22) lê `file_path` ou `notebook_path` e sai 0 quando ambos faltam. [format.sh](../plugins/kit/scripts/format.sh#L11) e [advise.sh](../plugins/kit/scripts/advise.sh#L13) também dependem de `file_path`. Trocar apenas o matcher deixa três comportamentos inativos.

- Interpretar a estrutura do patch sem executar seu texto. Reconhecer adição, atualização, exclusão e movimento. Verificar origem e destino, inclusive em lotes mistos. Não interpretar linhas do conteúdo como cabeçalhos. Rejeitar forma desconhecida, vazia ou ambígua com motivo explícito.
- Normalizar caminhos a partir do `cwd` efetivo, conferir links simbólicos, caixa, caminhos relativos e regras da pasta-mãe com [kit_check_write_path](../plugins/kit/scripts/lib.sh#L761). Só classificar como novo um destino que ainda não existe. Manter precedência de segredo e `deny_write` sobre `allow_write` e a exceção de criação de `protected_paths` sem `write: "deny"`.
- Se um único caminho for negado, negar a chamada inteira. Exigir um único JSON de decisão. O [helper atual](../plugins/kit/scripts/lib.sh#L877) emite `deny` e sai **0**. Um adaptador que verificar só o código de saída perderá a decisão. Testar que um lote com arquivo comum e um protegido não altera nenhum deles.

**2. Confirmação de comandos.** O [guarda atual](../plugins/kit/scripts/guard-bash.sh#L2303) usa `ask` para algumas operações. A [OpenAI informa que esse retorno pode deixar a chamada prosseguir](https://learn.chatgpt.com/docs/hooks#pretooluse). No adaptador Codex, converter `ask` em `deny` com orientação clara quando não houver confirmação nativa comprovada. Não usar `PermissionRequest` para tentar provocar uma pergunta. Preservar `deny`, deixar a política normal do cliente decidir quando o kit nada opõe e nunca emitir aprovação automática para simular confirmação.

No Codex, o adaptador deve transformar falhas internas detectáveis em negação explícita. Não há garantia equivalente comprovada para `onFailure: "block"` se o próprio processo não iniciar, expirar ou o hook não estiver autorizado. Testar ausência de jq, Bash, script e tempo excedido. Usar `commandWindows` se necessário, resolver Git Bash e passar caminhos com barras normalizadas. Em teste direto com Git Bash, o caminho absoluto do script só com barras invertidas impediu `session-context.sh` de localizar `lib.sh`. A mesma chamada com `/` funcionou. Testar também espaços e acentos.

Os seis grupos de `project-permissions.json` exigem relatório individual no Codex. `segredos` e `git-destrutivo` têm cobertura parcial nos guardas. `push`, `curl-wget`, `powershell` e `sandbox` dependem de controles do cliente ou de implementação adicional. Distinguir no diagnóstico o que está ativo, parcial, indisponível ou aguardando confiança. Não traduzir permissões Claude para aprovações amplas. Shell, entrada posterior por `write_stdin`, ferramentas hospedadas e ações externas têm coberturas diferentes. Os guardas complementam as permissões e o isolamento do sistema.

## Skills e agentes

Manter `/kit:nome` no Claude. No Codex, propor diretórios e nomes `kit-nome`, com seleção explícita pelo menu `/skills` ou por `$`. Validar o identificador oferecido pelo cliente depois da instalação. Gerar `SKILL.md` com `name` e `description` válidos e, para as seis entradas manuais, `agents/openai.yaml` com `policy.allow_implicit_invocation: false`, conforme o [guia de skills](https://learn.chatgpt.com/docs/build-skills). Testar descoberta e ativação separadamente.

Converter `$ARGUMENTS` em instrução para extrair o pedido do usuário, consultas Git injetadas em passos explícitos de leitura e `AskUserQuestion` em perguntas suportadas pelo cliente ou texto com pausa para resposta. Resolver links relativos a partir da skill instalada. Tratar `/compact`, `/clear`, `/rename`, `/reload-plugins` e limites de contexto de forma específica por cliente. Não depender de substituição automática ao ler um documento auxiliar.

| Skill em [skills/](../plugins/kit/skills/) | Ativação | Resultado que deve sobreviver à troca de cliente |
| --- | --- | --- |
| `setup` | Manual | Diagnóstico local sem escrita e sem exigir a outra CLI. Incluir dependências, caminho do Bash, versões, catálogo, recursos parciais e orientação de confiança. |
| `init` | Manual | Diagnóstico, proposta, confirmação, aplicação e reparo idempotente. Adaptar `adopt.md`, `new.md` e `stacks.md`. Separar instalação do cliente, configuração do projeto e sugestões de LSP. |
| `map` | Manual | Particionar por área, mapear integrações e fluxos, verificar evidências, manter `--update` e blocos manuais de `output.md`. Relatar custo indisponível quando não houver contagem. |
| `design` | Pode ser sugerida | Manter `passos.md` e `visual.md`, escolha da amostra, escopos app, página e componente, direção por área e `DESIGN.md` sem alterar produção. |
| `spec` | Pode ser sugerida | Entrevista, decisões, telas e casos de borda. Manter limites, proposta de divisão e revisão independente da SPEC. |
| `epic` | Manual | Confirmar fatias, dependências e critérios, gerar EPIC e uma SPEC revisada por fatia. Extrair o procedimento compartilhado com `spec` e `plan` sem acionar silenciosamente outra skill manual. |
| `plan` | Pode ser sugerida | Respeitar `template.md`, `must_haves`, interfaces, evidência, tarefas disjuntas, limites de tamanho e revisão. Registrar decisões de produto antes de continuar. |
| `execute` | Manual | Retomar a primeira caixa aberta, preservar árvores Git por wave e plano, validar `behavior`, `verify` e `done`. Adaptar `subagent-rules.md`, `ui-rules.md` e `ui.md`. Preservar F1 a F3 e F4 quando houver smoke. |
| `hunt` | Pode ser sugerida | Até três hipóteses com evidência a favor e contra, sem editar arquivos. Preservar investigação independente quando disponível. |
| `fix` | Pode ser sugerida | Reproduzir a falha, corrigir a causa, testar e revisar o diff. Para UI, distinguir achado, ausência de captura e medição incompleta. |
| `drift` | Manual | Filtrar planos concluídos, aceitar SPEC explícita, conferir divergências por SPEC, registrar puladas e produzir apenas `docs/specs/DRIFT.md`. |

### Papéis e independência da revisão

Manter os dez [agentes Markdown](../plugins/kit/agents/) no Claude. Para o Codex, empacotar instruções de papel em `roles/` e oferecer no `init` perfis de projeto `.codex/agents/kit-*.toml` com `name`, `description` e `developer_instructions`. O [contrato de subagentes do Codex](https://learn.chatgpt.com/docs/agent-configuration/subagents) define perfis de projeto e pessoais. Não assumir descoberta automática de `agents/*.md` dentro do plugin. Criar os TOML apenas com consentimento. Comparar a versão gerada anterior antes de atualizar, preservando edições manuais.

| Papel de origem | Responsabilidade e limite |
| --- | --- |
| `mapper`, `map-verifier` | O primeiro produz afirmações por unidade, integração e fluxo. O segundo confere amostras contra arquivos e linhas em contexto independente. |
| `investigator` | Localizar causa, reunir evidência e buscar contraexemplos. Restringir a consultas e testes pertinentes. |
| `spec-reviewer`, `plan-reviewer` | Revisar em contexto separado, preservar critérios, identificadores, severidades e formato de saída. |
| `test-writer` | Escrever somente testes, seguindo convenções existentes. Mostrar a falha esperada ou a execução bem-sucedida. |
| `code-reviewer`, `security-reviewer` | Revisar escopo, qualidade e riscos. Fornecer diff e lista de arquivos novos ao papel correto. Não delegar correções ao revisor. |
| `ui-reviewer` | Receber imagens, relatórios e direção aplicável. A sessão principal prepara a captura. Registrar a limitação se o cliente não entregar imagens ao revisor. |
| `drift-checker` | Comparar uma SPEC com o código e devolver divergências classificadas ou erro explícito. |

Preservar os modelos Claude `sonnet` e `opus` apenas em seus agentes de origem. No Codex, herdar o modelo e as permissões da sessão. Os campos de sandbox de um perfil de subagente não substituem os do pai. Reduzir capacidades compatíveis quando possível e testar o acesso real. Desligar o shell sem outra forma de ler o código também inviabiliza a revisão. Uma instrução de somente leitura, sozinha, não garante isolamento.

Substituir `general-purpose` por um executor disponível e autorizado. Limitar concorrência ao menor valor entre o fluxo e o cliente. Sem paralelismo, executar em série. Sem contexto independente, salvar o trabalho como **revisão pendente**, com instrução para retomada em outra sessão. Nunca registrar aprovação, marcar F1 ou apresentar uma revisão própria como independente. Só o coordenador altera o PLAN.

## Sequência de implementação e aceite

Cada etapa deve poder ser revisada e revertida separadamente. Os nomes de arquivos novos são propostas. A execução está organizada em três fases. A [fase 1](implementacao/01-claude-code.md) cobre a etapa 1. A [fase 2](implementacao/02-nucleo.md) antecipa o trabalho compartilhado das etapas 2, 3 e 5. A [fase 3](implementacao/03-codex.md) cobre a integração das etapas 2 a 7.

| Etapa | Entrega | Critério para avançar |
| --- | --- | --- |
| 1. Linha de base Claude | Corrigir YAML, permissões e descrições. Ajustar testes de `map` e `drift`. Registrar os contratos atuais. | CLI estrita aprova os três alvos, YAML preserva os campos das 11 skills e 10 agentes, permissões exercitadas com controles positivos e negativos. |
| 2. Pacote mínimo | Criar gerador, catálogo e `kit-setup`. Expor inicialmente só diagnóstico, sem hooks ativos. | Gerar duas vezes sem diferenças. Instalar a partir de cópia limpa em diretório com espaço, sem Claude disponível. Diagnóstico não escreve no projeto. |
| 3. Configuração e estado | Extrair resolução de raiz e estado por sessão, implementar adesão e inventário Codex. Adaptar `init`, `spec` e `plan` e os respectivos revisores. | Projeto Claude existente, projeto só com Codex e pasta vazia passam por adoção e reparo. Cancelar preserva todos os arquivos. Repetir não duplica regras. SPEC iniciada em um cliente pode ser planejada no outro. |
| 4. Proteção | Introduzir adaptadores de comandos e patches, decisões de `PreToolUse` e pós-processamento. | Lotes mistos são negados por inteiro, `ask` nunca se converte em liberação, caminhos reais e links seguem a política. Declarar plataformas parciais até testar os clientes reais. |
| 5. Ciclo do turno | Adaptar contexto, compactação, gate, exceções justificadas e conclusão. | Duas sessões preservam suas bases. Commit durante turno, merge, fast-forward, correção seguida de nova falha e cancelamento têm resultados explícitos, sem ciclo infinito ou notificação indevida. |
| 6. Fluxos completos | Entregar demais skills e papéis, mapa, UI, captura e revisões. | Um cliente planeja e o outro executa, depois inverter os papéis. Testar retomada, árvore de trabalho já alterada, arquivos novos, revisão indisponível, UI sem navegador e mapa incremental. |
| 7. Distribuição | Publicar a matriz de recursos comprovados, instalação, atualização e reversão no README. Atualizar referência, decisões, contribuição, CI e changelog. | Instalação limpa e atualização preservam o Claude. Desinstalação do pacote Codex não remove o contrato, documentos, regras ou arquivos de usuário. |

### Testes e CI

Há **141 arquivos de teste**, incluindo 14 arquivos JSON com 875 casos declarados, 11 scripts na raiz de `tests/` e projetos de apoio em `adopt`, `execute`, `permissions`, `plan`, `reviewers`, `sample` e `ui`. Essa contagem não é uma medida de casos executados.

- Manter [run-tests.sh](../tests/run-tests.sh) e as fixtures Claude. Criar `tests/codex/` para entradas e respostas sanitizadas capturadas na CLI e um executor de contratos comum. Atualizar `groups_for_file` para testar novos caminhos no `--changed`. Preservar uma linha por caso nas fixtures existentes.
- **Matriz obrigatória dos adaptadores** — arquivo novo e existente, exclusão, movimento para caminho protegido e para fora dele, lote misto, entrada inválida, symlink, caixa, CRLF, espaços, acentos, permissão indecisa, retorno JSON com saída 0, dependência ausente e timeout. Confirmar que a árvore permanece intacta em cada negação.
- **Verificação do turno** — testar plano ativo, snapshot, alteração anterior ao turno, commit local, merge aberto e concluído, atualização por fast-forward, pasta-mãe com dois repositórios, dispensa vazia ou válida, segunda falha e concorrência A/B. Provar que nenhum comando do projeto roda antes da adesão. Usar `KIT_NOTIFY_DRY_RUN=1` e destinos fictícios.
- **Testes com clientes reais** — preservar `run-adopt-test.sh` e os nove `run-*-live-test.sh` de design, drift, execute, guards, permissions, plan, reviewers, skills e UI. Reaproveitar os projetos, criando um executor Codex separado. Os testes Claude dependem de `claude -p`, nomes de ferramentas e eventos próprios. Comparar efeitos, documentos e decisões. Manter sessões pagas fora do CI automático sem credenciais.
- **CI nas três plataformas** — manter Linux, Windows e macOS com Bash 3.2, executar sintaxe, YAML, JSON, TOML, integridade de referências e comparação do pacote gerado. Testar o pacote fora do checkout. Hoje a [validação pela CLI é condicional](../tests/run-tests.sh#L3426). Criar uma execução com versões registradas das duas CLIs para que a ausência da ferramenta seja visível. Incluir `ts-lsp` explicitamente.

Comandos de referência disponíveis hoje, a partir da raiz em Bash. Para mudanças de scripts e hooks, usar a suíte completa no lugar de apenas `--changed`.

```bash
claude plugin validate .claude-plugin/marketplace.json --strict --json
claude plugin validate plugins/kit --strict --json
claude plugin validate plugins/ts-lsp --strict --json
bash tests/run-tests.sh --changed
bash tests/run-tests.sh
```

### Piloto e reversão

**Somente após a etapa 2**, em perfil de teste limpo do Codex, executar a partir da raiz que contém o catálogo novo. Interromper se o catálogo listado não for `stack-kit`.

```bash
codex plugin marketplace add .
codex plugin list --marketplace stack-kit --available --json
codex plugin add kit@stack-kit
codex plugin list --marketplace stack-kit --json
```

Abrir uma sessão nova. Conferir `/skills` e, nas etapas com hooks, revisar cada definição em `/hooks`. [O Codex ignora hooks pendentes de confiança](https://learn.chatgpt.com/docs/hooks#review-and-trust-hooks) e pode exigir nova revisão após mudanças nos scripts do pacote. Verificar se ficou uma instalação antiga de `kit@claude-kit` **dentro do Codex** e evitar dois conjuntos ativos. No Claude, conferir `/reload-plugins` e `/kit:setup`. Registrar versão, sistema, shell, eventos observados e limitações por execução.

Para reverter o piloto isolado, remover apenas o pacote e o catálogo de teste criados pelo piloto.

```bash
codex plugin remove kit@stack-kit
codex plugin marketplace remove stack-kit
```

Conferir os arquivos criados pelo `init` contra o inventário anterior. Remover apenas os exclusivos do piloto que continuem inalterados e tenham remoção aprovada. Preservar `.claude/kit.json`, planos, documentos e projetos existentes. Reverter uma mudança no núcleo comum exige restaurar a versão anterior dos dois pacotes e repetir os testes de compatibilidade.

## Como retomar numa sessão nova

Abrir [docs/andamento.md](andamento.md#retomada) e seguir o item registrado ali. Conferir o histórico, as [convenções do projeto](../CONTRIBUTING.md) e os arquivos indicados pelo roteiro da fase. Manter o estado das tarefas no painel e atualizar a matriz de suporte só com comportamentos observados.
