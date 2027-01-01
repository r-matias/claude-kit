# Fase 1 · Estabilizar o Claude Code

[Andamento e histórico](../andamento.md#quadro-de-execução) · [Diagnóstico e fontes da Anthropic](../plano-claude-code-codex.md#ajustes-no-claude-code) · [Fase 2](02-nucleo.md)

**Objetivo** — estabelecer uma versão Claude verificável antes de extrair o núcleo comum. Corresponde à etapa técnica 1. A análise inicial já está em [S01](../andamento.md#s01). Registrar o estado de cada item somente no [quadro](../andamento.md#quadro-de-execução).

Executar A1 a A7 na ordem apresentada. São correções independentes, portanto um impedimento localizado pode permitir avançar em outro item sem fechar o anterior. A8 depende de A1 a A7. Quando um risco não se confirmar, registrar a prova e a decisão de manter o comportamento.

## A1

### Preservar os metadados da skill setup

**Onde começar** — [plugins/kit/skills/setup/SKILL.md](../../plugins/kit/skills/setup/SKILL.md#L3). O texto `Só verifica: não grava` está em uma descrição YAML sem aspas. O validador do Claude aceitou o pacote. O PyYAML 6.0.3 rejeitou a descrição.

1. Rodar o teste abaixo antes da edição. Ele usa Python com PyYAML como diagnóstico local. A expectativa na revisão inicial é erro de sintaxe no cabeçalho de `setup`.
2. Colocar a descrição inteira entre aspas ou usar bloco YAML `>-`. Preservar a descrição, o modelo de invocação manual, os comandos permitidos e o corpo da skill. Conferir o diff.
3. Repetir o teste. Rodar `claude plugin validate plugins/kit --strict --json` e `bash tests/run-tests.sh --changed`. Registrar os resultados, a versão usada e qualquer limitação.
4. Avaliar uma regressão automatizada no grupo `g_estaticas` de [run-tests.sh](../../tests/run-tests.sh#L3004) ou no CI. Se adicionar um analisador à CI, instalar a dependência explicitamente no job e mantê-la fora do runtime do plugin.

```bash
python - <<'PY'
from pathlib import Path
import yaml

kit = Path("plugins/kit")
skills = sorted(kit.glob("skills/*/SKILL.md"))
agents = sorted(kit.glob("agents/*.md"))
assert (len(skills), len(agents)) == (11, 10)
for path in skills + agents:
    front = path.read_text(encoding="utf-8-sig").split("---\n", 2)
    assert len(front) == 3 and not front[0], path
    meta = yaml.safe_load(front[1])
    name = path.parent.name if path in skills else path.stem
    assert meta["name"] == name and meta["description"].strip(), path
    if name == "setup":
        assert meta["disable-model-invocation"] is True
        for action in ("check", "status"):
            assert 'setup.sh" ' + action + ')' in meta["allowed-tools"], path
print("11 skills e 10 agentes com metadados válidos")
PY
```

**Aceite** — reproduzir a falha inicial e obter sucesso depois da correção, com os dois comandos de `setup` preservados. Em A8, confirmar a invocação real. Não alterar permissões de outras skills neste item.

## A2

### Corrigir regras de criação e atualização por caminho

**Arquivos** — [map](../../plugins/kit/skills/map/SKILL.md#L6), [drift](../../plugins/kit/skills/drift/SKILL.md#L6) e [teste que exige a dupla de permissões](../../tests/run-tests.sh#L3205).

Remover somente as regras `Write(caminho)` redundantes e preservar as equivalentes `Edit(caminho)` para todos os destinos já autorizados. Manter `Write` como ferramenta nos hooks. Trocar o teste literal por verificações de escopo que detectem tanto permissões ausentes quanto abrangentes demais.

**Aceite** — provar criação e atualização de `DRIFT.md` e dos mapas, inclusive em repositórios filhos. Em modo padrão, a skill não deve pré-aprovar um destino alheio. Usar [run-drift-live-test.sh](../../tests/run-drift-live-test.sh) e complementar a cobertura de `map` em [run-permissions-live-test.sh](../../tests/run-permissions-live-test.sh). Asserções locais e ensaios reais devem ser registrados separadamente.

## A3

### Tornar a confirmação de push previsível

**Arquivos** — [project-permissions.json](../../plugins/kit/templates/project-permissions.json#L31), [setup.sh](../../plugins/kit/scripts/setup.sh), [init](../../plugins/kit/skills/init/SKILL.md), [README](../../README.md#L66) e [referência](../reference.md).

O grupo `push` grava apenas `Bash(git push *)`. **Decisão de 30/12/2026** — a ferramenta PowerShell é coberta pelo guarda quando o grupo está em `permissions.groups`. Uma regra `PowerShell(git push *)` foi descartada porque religa a ferramenta que um deny de Bash desligou. Evidência em [S06](../andamento.md#s06).

**Aceite** — testar grupo ativado e desativado, PowerShell bloqueado, push comum, bloqueio de push forçado, conflitos no merge aditivo e reparo idempotente. Usar somente um remoto local descartável. Distinguir decisão do grupo, decisão do guarda e pergunta padrão do cliente. Atualizar a tabela de cobertura e as ressalvas de modos sem confirmação.

## A4

### Restringir pré-aprovações

**Arquivos** — [execute](../../plugins/kit/skills/execute/SKILL.md#L6), [init](../../plugins/kit/skills/init/SKILL.md#L6), [testes de permissões](../../tests/run-permissions-live-test.sh) e [plugin de teste](../../tests/permissions/plugin/).

Conferir o comando necessário para consultar a branch e restringir `Bash(git branch *)`. Rever instalações globais pré-aprovadas em `init`, separando o diagnóstico e a apresentação da proposta da execução confirmada.

**Aceite** — a consulta necessária carrega inclusive em repositório sem commits. A pré-aprovação não cobre alteração de branch. Cancelar o init não instala nem grava nada. Usar executáveis simulados para instalações. Verificar leitura de recursos do plugin com e sem a permissão.

## A5

### Delimitar comandos injetados e versão mínima

**Arquivos** — [skills](../../plugins/kit/skills/), [hooks.json](../../plugins/kit/hooks/hooks.json), [lib.sh](../../plugins/kit/scripts/lib.sh#L892), [CI](../../.github/workflows/tests.yml) e [requisitos](../../README.md#requisitos-e-plataformas).

Comparar as consultas injetadas de `init`, `map`, `execute`, `fix` e `hunt` com o inventário de 12 usos. Na primeira entrega, preservar o mínimo 2.1.295 e verificar que a coleção contém só consultas conhecidas, incluindo o conteúdo dos comandos. Reavaliar a adoção de `PreSkillShellCommand` com a documentação vigente e medir impacto antes de elevar o mínimo.

**Aceite** — exemplo de consulta desconhecida é detectado no teste, as consultas previstas continuam disponíveis e a documentação descreve o alcance real de `PreToolUse`. Se o mínimo mudar, alinhar diagnóstico, hooks, README, testes e changelog.

## A6

### Tornar determinística a relação entre formatação e aviso

**Arquivos** — [hooks.json](../../plugins/kit/hooks/hooks.json), [format.sh](../../plugins/kit/scripts/format.sh), [advise.sh](../../plugins/kit/scripts/advise.sh) e fixtures de [formatação](../../tests/fixtures/format.json) e [avisos](../../tests/fixtures/advise.json).

Criar caso controlado em que o formatter desloca ou remove uma linha com aviso. Verificar o resultado de execuções concorrentes. Quando o aviso depender do conteúdo final, coordenar formatação e releitura no mesmo fluxo de pós-edição e preservar a falha do formatter.

**Aceite** — aviso aponta para a linha final correta, sem duplicação na mesma sessão. Cobrir formatter ausente, erro, nenhuma regra aplicável e dois arquivos editados. Testar o registro dos hooks, os tempos limite e a saída JSON. Rodar a suíte completa se houver mudança de script ou hook.

## A7

### Explicar e diagnosticar o limite do ts-lsp

**Arquivos** — [guard.mjs](../../plugins/ts-lsp/scripts/guard.mjs), [manifesto LSP](../../plugins/ts-lsp/.claude-plugin/plugin.json), [setup.sh](../../plugins/kit/scripts/setup.sh), [teste do servidor](../../tests/run-tests.sh#L3086) e [README](../../README.md#lsp-de-typescript-com-teto-de-memória).

Distinguir limite de heap do tsserver e teto da árvore de processos. Simular indisponibilidade da medição e conferir o aviso sem depender de permissões administrativas. Expor no diagnóstico a falha da medição quando aplicável. A falha observada na sandbox foi de acesso à consulta, não prova de defeito na rotina de encerramento.

**Aceite** — servidor falso repassa stdio, exceder o teto com medição disponível encerra a árvore e sai com código 1, falha de medição avisa e não corrompe o protocolo. Verificar `node --check plugins/ts-lsp/scripts/guard.mjs`. O plugin independente só muda de versão se receber alteração própria.

## A8

### Fechar a versão de referência

Revisar os itens A1 a A7 e executar na raiz os comandos abaixo.

```bash
claude plugin validate .claude-plugin/marketplace.json --strict --json
claude plugin validate plugins/kit --strict --json
claude plugin validate plugins/ts-lsp --strict --json
bash tests/run-tests.sh
```

Com autorização para sessões reais, validar os fluxos afetados com os scripts de [permissões](../../tests/run-permissions-live-test.sh), [skills](../../tests/run-skills-live-test.sh), [drift](../../tests/run-drift-live-test.sh), [guardas](../../tests/run-guards-live-test.sh) e [adoção](../../tests/run-adopt-test.sh). Confirmar que o teste usa o pacote correto. Para revisão independente, registrar os achados e as correções. Se faltar uma validação exigida, explicitar no quadro o que falta.

**Saída da fase** — registrar revisão, versões, clientes, plataformas, total dos testes e limites aceitos. Atualizar [CHANGELOG](../../CHANGELOG.md), documentação e manifestos conforme a entrega. Registrar eventual publicação separadamente. Próximo item técnico disponível após o aceite — [B1](02-nucleo.md#b1).

## A9

### Deixar o agente limpar a própria pasta temporária

Item incluído depois da publicação da fase, a pedido do usuário. Não depende dos outros.

**Arquivos** — [guard-bash.sh](../../plugins/kit/scripts/guard-bash.sh) (`rm_target_unsafe`, usada na remoção, e `check_find`), [fixtures do Bash](../../tests/fixtures/guard-bash.json), [fixtures do PowerShell](../../tests/fixtures/guard-pwsh.json), [contratos](../contratos.md) e [referência](../reference.md#hooks).

**Problema** — o Claude Code dá a cada sessão uma pasta temporária (scratchpad) fora do projeto. O agente cria cópias e saídas ali, mas o guarda nega toda remoção recursiva fora do projeto. As sobras ficam no disco até alguém apagar à mão. Observado em B1, com uma cópia do repositório.

1. **Identificar a pasta com segurança.** Levantar como o hook descobre o scratchpad da sessão atual: campo da entrada, variável de ambiente ou formato do caminho em cada sistema. Preferir uma fonte que ligue a pasta à sessão. Se só houver o formato do caminho, registrar o risco de alcançar a pasta de outra sessão aberta e decidir com o usuário antes de liberar.
2. **Liberar só o que está dentro dela.** Permitir remoção recursiva de caminho literal, já normalizado, abaixo do scratchpad. Continuar negando a própria pasta, as pastas acima, o resto do diretório temporário, `..` que saia dela, variável, substituição, glob no primeiro nível e caminho que passe por symlink ou junction para fora.
3. **Evitar a sobra na origem.** Medir o que os scripts do kit e a suíte deixam para trás, inclusive quando são interrompidos, e corrigir. Orientar as skills e os agentes que criam cópias temporárias a apagá-las no fim.
4. **Tratar as sobras antigas.** Medir o que já existe no diretório temporário do Claude Code e verificar se o cliente faz limpeza própria. O kit não apaga nada de outra sessão sem pedido. Se a medição justificar, propor um comando que lista tamanho e idade e só apaga com confirmação.

**Aceite** — nos modos Bash e PowerShell, o agente apaga uma subpasta do scratchpad sem pergunta nem bloqueio. Cada negação do passo 2 tem teste próprio, e as fixtures atuais de remoção fora do projeto continuam negadas. Um contrato novo mostra a liberação e a negação; os outros não mudam. Suíte completa aprovada e uma sessão real, com autorização, em que a pasta some do disco.

## A10

### Conferir no projeto as formas que partem o alvo

Item aberto pela revisão de A9. Os furos já existiam antes dela e valem para alvo dentro do projeto.

**Arquivos** — [guard-bash.sh](../../plugins/kit/scripts/guard-bash.sh) (`rm_target_unsafe`, `check_win_rm`) e os casos do grupo `guardas` em [run-tests.sh](../../tests/run-tests.sh).

**Problema** — o guarda confere um caminho e o shell apaga outro. Três formas passaram na revisão, sem executar a remoção:

1. No PowerShell 7, caminho do projeto com `..` escrito em escape unicode.
2. `cd` para uma pasta do projeto que não existe, seguido de alvo relativo. O `cd` falha e o alvo vale a partir da pasta anterior.
3. No PowerShell, pasta de uma letra na raiz da unidade, como `/x`, ao lado de um alvo do projeto. Ela é lida como opção do cmd e não é conferida.

Verificar também as outras formas fechadas em A9 (espaço entre aspas, chaves, `%VAR%` com vírgula, continuação de linha). A lista do que pode, usada na pasta temporária, não serve aqui: negaria remoções comuns do projeto em comandos compostos.

**Aceite** — cada forma tem teste que falha antes e passa depois, nos modos em que existe. As remoções liberadas hoje nas fixtures e nos contratos continuam liberadas. Suíte completa aprovada e revisão independente do guarda.
