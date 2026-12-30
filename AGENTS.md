# Manutenção do kit

Para continuar a implementação do suporte a Claude Code e Codex ou consultar o progresso, comece por [docs/andamento.md](docs/andamento.md). Leia a seção Retomada, o último registro e o roteiro do item indicado. Confira o estado do Git antes de editar. O [plano técnico](docs/plano-claude-code-codex.md) contém as decisões propostas e os testes da análise inicial.

Ao trabalhar nessa iniciativa, mantenha o painel atualizado com o item, os arquivos alterados, testes e resultados, bloqueios e próxima ação. Registre também trabalho parcial antes de encerrar ou compactar a sessão. Preserve alterações preexistentes. Não faça commit nem publique sem pedido explícito.

Consulte [CONTRIBUTING.md](CONTRIBUTING.md) para os testes. Para documentação, use `bash tests/run-tests.sh --changed`. Para scripts ou hooks, rode `bash tests/run-tests.sh`. Mantenha compatibilidade com Bash 3.2. Teste os arquivos do checkout, pois o plugin instalado pode usar outra versão em cache.
