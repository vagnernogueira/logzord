# Logzord

Visualizador de logs em tempo real com suporte a streaming contínuo, play/pause com retomada por offset e múltiplos alvos de log.

## Visão Geral

O Logzord é uma SPA Vue 3 com backend Node.js que permite monitorar arquivos de log diretamente no navegador via WebSocket. O sistema suporta listagem de alvos de log configurados, streaming contínuo com baixa latência e controle de pausa/retomada a partir do byte exato de interrupção.

## Stack de Tecnologias

| Camada | Tecnologia |
| :--- | :--- |
| **Frontend** | Vue 3 · TypeScript · Vite |
| **Shell de UI** | `@vagnernogueira/vsshellcode` (casca estilo VS Code: title bar, activity bar, sidebar, abas, status bar, command palette) |
| **Backend** | Node.js · Express · WebSocket (`ws`) |
| **Persistência** | Arquivos de log do filesystem (read-only) · `targets.json` |
| **Infraestrutura** | Podman/Docker Compose · imagem única (Nginx + Node sob supervisord) |

## Principais Funcionalidades

- Interface estilo VS Code (`@vagnernogueira/vsshellcode`): árvore de logs na sidebar, uma aba por log aberto, filtro/play/gravação na title bar, status de conexão e offset na status bar, command palette
- Listagem de alvos de log configurados via `targets.json`
- Streaming contínuo de logs via WebSocket
- Pausa e retomada a partir do fim da última linha completa
- Navegação Rewind/Fast Forward em páginas de `pageLines` linhas (`backend/config.json`)
- Quadro de Análise: gravação das linhas filtradas com exportação
- Download do arquivo de log da aba em foco (`.gz` acima de 5 MiB, comprimido no servidor)

## Como Usar

1. Abra uma instância do Logzord. Na árvore **Logs**, expanda um grupo e selecione um arquivo em atividade. Uma nova aba começa a acompanhar o log.
2. Clique em **Pausar streaming** e anote o valor de **OFFSET** na barra inferior. Enquanto o arquivo recebe novas linhas, a posição na tela permanece a mesma.
3. Clique em **Iniciar streaming**. As linhas acumuladas durante a pausa aparecem uma vez e o contador avança em bytes.
4. Digite `ERROR` em **Filtrar logs...**. Só ficam visíveis as linhas que contêm esse texto em maiúsculas. Limpe o campo para rever as demais linhas da aba.

Se o arquivo estiver parado, o contador só avança quando chega outra linha completa. Consulte o [guia de operação](./_docs/architecture/operacao.md) para testar o exemplo com um arquivo fictício ou conferir a conexão.

## Guia de Onboarding para desenvolvedores

### Pré-requisitos

Use GNU Make, npm e a versão de Node.js indicada em [delivery.json](./delivery.json). Com nvm, na raiz do projeto, execute o comando abaixo.

```bash
nvm install "$(node -p 'require("./delivery.json").nodeVersion')"
```

### GitHub Packages

O frontend consome `@vagnernogueira/vsshellcode` pelo GitHub Packages. O `.npmrc` na raiz do workspace direciona o escopo `@vagnernogueira` para o registry npm do GitHub e referencia `GITHUB_TOKEN` sem versionar credenciais.

O token usado para instalar a dependência precisa ter permissão só `read:packages` — não reaproveite o token de autenticação interativa do `gh` CLI (`gh auth token`), que tem escopo bem mais amplo. Gere um PAT dedicado em `https://github.com/settings/tokens/new` (clássico, escopo `read:packages`) e guarde em `~/.env` sob a chave `GITHUB_PACKAGES_TOKEN` (nome agnóstico de projeto, reutilizável em outros repositórios). Antes de instalar ou construir:

```bash
source ~/.env && export GITHUB_TOKEN="$GITHUB_PACKAGES_TOKEN"
```

Em CI, o secret `GH_PACKAGES_TOKEN` (mesmo PAT, escopo `read:packages`) é injetado pelo workflow; nunca grave o valor no repositório.

### Instalação, execução e testes

```bash
npm ci
make dev
```

Abra a URL que o Vite indicar. O backend atende em `localhost:3001`. Em outro terminal, na raiz do repositório, execute as verificações abaixo. Os testes do script de saúde usam `jq` e simulam o `curl`.

```bash
make test         # testes de saúde, backend e frontend
make check        # versões, saúde, lint, tipos, testes e build
make build-local  # só a compilação da interface
```

Para configurar alvos, gerar logs locais, construir a imagem ou usar o Compose, veja [Operação](./_docs/architecture/operacao.md).

## Documentação Adicional

- [Arquitetura](./_docs/ARCHITECTURE.md) e [documentação técnica](./_docs/)
- [Frontend](./_docs/architecture/frontend.md), [HTTP e WebSocket](./_docs/architecture/streaming.md) e [operação](./_docs/architecture/operacao.md)
- [ADR-001 sobre a retomada em bytes](./_docs/decisoes/ADR-001-resume-offset.md)
- [Requisitos](./_docs/PRD.md) e [orientações para agentes](./AGENTS.md)
