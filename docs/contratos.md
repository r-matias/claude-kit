# Contratos dos scripts do kit

[Andamento](andamento.md) · [Roteiro da fase 2](implementacao/02-nucleo.md#b1) · [Referência dos hooks](reference.md#hooks)

O que cada script recebe, devolve e grava hoje, no `kit` 0.10.17. É a linha de base da fase 2: a separação do núcleo não pode mudar nada daqui sem registro. As regras de cada hook estão na [referência](reference.md#hooks); aqui fica só a fronteira com o cliente.

A prova está em [tests/contracts/](../tests/contracts/): transcrições com entrada, exit, stdout, stderr e arquivos criados, alterados ou apagados. A suíte compara tudo, não um trecho.

```bash
bash tests/run-tests.sh contratos                       # compara com a linha de base
bash tests/run-tests.sh "contrato: gate-merge"          # um caso
KIT_CONTRACTS_WRITE=1 bash tests/run-tests.sh contratos # regrava
```

Regravar só quando a mudança de comportamento for a intenção do item. Leia o diff das transcrições e registre a mudança no [andamento](andamento.md).

## Códigos e vereditos

O código do processo não é o veredito. Um `deny` sai com exit 0; quem lê só o código entende como liberado.

| Resultado | Exit | stdout | stderr | Quem produz |
| --- | --- | --- | --- | --- |
| Sem decisão: o cliente aplica as permissões dele | 0 | vazio | vazio | guardas |
| Negar | 0 | JSON com `permissionDecision: "deny"` e o motivo, sempre com a frase contra contorno | vazio | guardas |
| Pedir confirmação; em `bypassPermissions` vira negar | 0 | JSON com `permissionDecision: "ask"` | vazio | `guard-bash`, `guard-pwsh` |
| Entrada vazia ou ilegível, `jq` ausente, erro interno | 2 | vazio | motivo | guardas |
| Aviso ao modelo | 0 | JSON com `additionalContext` | vazio | `post-edit` |
| Formatter falhou ou passou do limite | 2 | vazio | erro e, depois, os avisos em texto | `post-edit` |
| Turno bloqueado: o modelo continua | 2 | vazio | uma mensagem com todas as falhas | `verify-gate` |
| Turno liberado ainda vermelho, na passada seguinte ao bloqueio | 0 | JSON com `systemMessage` | vazio | `verify-gate` |
| Turno liberado, adiado ou sem nada a verificar | 0 | vazio | vazio | `verify-gate` |
| Contexto da sessão | 0 | texto puro | vazio | `session-context` |

Sem `jq`, os guardas bloqueiam, o `session-context` avisa em JSON montado à mão e os outros hooks saem com 0 sem fazer nada. O guarda de Bash libera só o comando exato que instala o `jq`.

## Entradas dos hooks

JSON no stdin. Campo ausente vale como vazio. Sem `cwd`, vale `CLAUDE_PROJECT_DIR` e, sem ela, a pasta do processo. Caminhos podem vir com `\`.

| Script | Evento | Campos lidos |
| --- | --- | --- |
| `guard-bash.sh`, `guard-pwsh.sh` | PreToolUse | `tool_input.command`, `cwd`, `permission_mode`, `scratchpad_dir` |
| `guard-files.sh` | PreToolUse | `tool_name`, `tool_input.file_path` ou `tool_input.notebook_path`, `cwd` |
| `post-edit.sh` (`format.sh`, `advise.sh`) | PostToolUse | `tool_input.file_path`, `cwd`, `session_id` |
| `verify-gate.sh` | Stop | `hook_event_name`, `session_id`, `stop_hook_active`, `cwd`, `background_tasks[]` com `type` e `status` |
| `session-context.sh` | SessionStart | `session_id`, `source`, `cwd`, `scratchpad_dir` |
| `session-context.sh --plan-only` | UserPromptSubmit | `session_id`, `cwd` |
| `pre-compact.sh` | PreCompact | `session_id`, `trigger`, `cwd` |
| `notify.sh` | Notification | `cwd`, `message`, `title` |

O interpretador não vem na entrada: `guard-pwsh.sh` carrega o `guard-bash.sh`, que reconhece o modo PowerShell pelo nome de quem o carregou. Matchers, limites de tempo e `onFailure` estão em [hooks-registrados.txt](../tests/contracts/hooks-registrados.txt).

## Efeitos em disco

`<tmp>` é `TMPDIR`, `TMP` ou `/tmp`. `<raiz>` é o repositório do `cwd` ou, sem git, o próprio `cwd`; no `turn-start`, é a pasta do `kit.json` mais próximo.

| Arquivo | Grava | Lê ou apaga | Chave |
| --- | --- | --- | --- |
| `<gitdir>/kit-turn-head`: `sessão hash`; o horário do arquivo é o início do turno | `session-context --plan-only` | gate e avisos leem | uma por diretório git: **a última sessão vence** |
| `<raiz>/.claude/state/turn-start`: sessão | `session-context --plan-only`, com `notify.done` | gate liberado apaga | uma por projeto: **a última sessão vence** |
| `<raiz>/.claude/state/kit-snapshot.md` | `pre-compact` | `session-context` lê com `source: compact`, até 2 horas | uma por projeto: **a última sessão vence** |
| `<raiz>/.claude/kit-skip` | usuário ou modelo | gate liberado apaga e registra | uma por projeto: **a primeira sessão a terminar consome** |
| `docs/claude-adoption.md`, se existe, ou `.claude/kit-skip.log` | gate, ao consumir o `kit-skip` | — | por projeto, só acrescenta |
| `<gitdir>/kit-verify-<raiz>`: hash do último estado aprovado | gate verde | gate pula os comandos se o estado é o mesmo | por raiz do `kit.json` |
| `<tmp>/kit-gate-<sessão>` | gate adiado | gate seguinte apaga; enquanto existe, o início do turno não é regravado | por sessão |
| `<tmp>/kit-repos-<sessão>` | quem lista os repositórios | mesmos scripts; o gate sempre refaz | por sessão |
| `<tmp>/kit-advise-<sessão>` | `advise` | `advise`, para não repetir aviso | por sessão; sem `session_id`, todas usam `sem-sessao` |
| `.claude/state/ui/<nome>/` | `ui.sh capture` | revisão de interface | por nome da captura |

O início de sessão apaga do `<tmp>` as marcas `kit-*` com mais de um dia. Os guardas não gravam nada.

## Decisões que a extração precisa manter

- **Pasta temporária da sessão.** Vem só do campo `scratchpad_dir`, nunca do formato do caminho. Libera remoção recursiva de caminho literal abaixo dela, conferido também depois de resolver symlink e junction. Sem o campo, ou com valor que não seja absoluto e terminado em `/scratchpad`, ou se o comando tiver algo além de remoção direta, `ls` e `echo` com palavras simples, nada fora do projeto é liberado. Caso em [pasta-temporaria.txt](../tests/contracts/pasta-temporaria.txt).
- **Configuração.** Comandos vêm do `kit.json` mais próximo do arquivo; regras de domínio e proteções, de todos até a pasta da sessão. Acima da pasta da sessão, nada vale.
- **`{files}`.** Recebe os alterados que existem, citados e relativos à raiz do `kit.json`. Comando que usa `{files}` e só tem arquivo apagado não roda.
- **Turno.** Os comandos recebem tudo que mudou desde o início do turno. `coupled_changes` e `diff_deny` ignoram o que veio de merge ou de fast-forward. Sem conseguir separar, cobram tudo e dizem o motivo em `[merge]` ou `[head]`.
- **`kit-skip`.** Libera só `coupled_changes` e `diff_deny`. Fica guardado enquanto outra verificação falha. O gate verde o consome mesmo sem regra violada, e o registro diz `nenhuma regra violada`.
- **Plano ativo.** Tem caixa `- [ ]` pendente e mudou há menos de 14 dias. Conta `docs/specs/**/PLAN.md` e as pastas de `plan_dirs`.

## Scripts chamados pelas skills

| Script | Exit | Efeito em disco |
| --- | --- | --- |
| `setup.sh` | 0 ok; 1 falta dependência ou há item ignorado; 2 uso ou entrada inválida; 3 `--kit` sem `permissions.groups` | só `permissions` grava, no arquivo de proposta |
| `merge-json.sh` | 0 ok; 1 perda detectada; 2 uso, JSON inválido ou `settings.local.json` | só `--apply`, com backup do arquivo existente |
| `inventory.sh` | 0 ok; 2 sem `jq` ou pasta inexistente | nenhum |
| `map-partition.sh` | 0 ok; 1 sem repositório ou mapa ausente ou desatualizado; 2 uso ou dependência | nenhum |
| `wave-base.sh` | 0 ok; 1 uso ou fora de repositório | objetos git; não toca no index |
| `ui.sh` | 0 sem achado; 1 com achado; 2 uso; 3 sem meio de captura; 4 app não respondeu; 5 incompleta | `capture` grava em `.claude/state/ui/<nome>/` |

## Falhas conhecidas

Transcrições com o prefixo `conhecida-` descrevem um defeito, não o desejado. O item que corrigir o defeito vai reprovar o caso: troque a transcrição pela do comportamento certo e tire o prefixo.

| Caso | O que acontece hoje | Corrigir em |
| --- | --- | --- |
| [conhecida-b4-inicio-do-turno](../tests/contracts/conhecida-b4-inicio-do-turno.txt) | A sessão A commita, B começa um turno e o commit de A não é verificado por ninguém. | [B4](implementacao/02-nucleo.md#b4) |
| [conhecida-b4-concluido](../tests/contracts/conhecida-b4-concluido.txt) | B começa um turno e A termina sem o aviso de concluído. | [B4](implementacao/02-nucleo.md#b4) |
| [conhecida-b4-snapshot](../tests/contracts/conhecida-b4-snapshot.txt) | A volta da compactação com o snapshot de B. | [B4](implementacao/02-nucleo.md#b4) |
| [conhecida-b4-kit-skip](../tests/contracts/conhecida-b4-kit-skip.txt) | B é liberado com a justificativa de A, e A fica bloqueado. | [B4](implementacao/02-nucleo.md#b4) |
| [conhecida-b2-segredos-no-filho](../tests/contracts/conhecida-b2-segredos-no-filho.txt) | Com o `cwd` num repositório filho, o grupo `segredos` da pasta-mãe não vale. | [B2](implementacao/02-nucleo.md#b2) |

## O que as transcrições não cobrem

- Ausência de `jq` e erro interno dos guardas estão nos grupos `semjq` e `guardas` da suíte. Os demais comandos e caminhos dos guardas estão nas [fixtures](../tests/fixtures/).
- `ui.sh` e `inventory.sh` dependem da máquina ou têm saída longa. Seguem nos grupos `interface` e `apoio_init`. Só o uso errado do `ui.sh` tem transcrição.
- Diretório git sem permissão de escrita: a marca do turno não é gravada, sem aviso. Leitura do código, sem teste. B4 define o comportamento.
- As transcrições simulam as chamadas do Claude Code. Não provam o que o cliente faz com cada resposta.
