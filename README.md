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
- Controle play/pause com retomada exata por byte offset
- Navegação Rewind/Fast Forward em páginas de `pageLines` linhas (`backend/config.json`)
- Quadro de Análise: gravação das linhas filtradas com exportação
- Download do arquivo de log da aba em foco (`.gz` acima de 5MB, comprimido no servidor)

## Guia de Onboarding

### Pré-requisitos

- Node.js 24+
- Podman ou Docker com Compose
- `curl` e `jq` no host: `make run`, `make status` e `make test-image` conferem a saúde com `scripts/health.sh`, que valida `GET /api/config` com `jq` e não depende de Node no PATH (`make test` cobre o script com `scripts/test-health.sh`)

### GitHub Packages

O frontend consome `@vagnernogueira/vsshellcode` pelo GitHub Packages. O `.npmrc` na raiz do workspace direciona o escopo `@vagnernogueira` para o registry npm do GitHub e referencia `GITHUB_TOKEN` sem versionar credenciais.

O token usado para instalar a dependência precisa ter permissão só `read:packages` — não reaproveite o token de autenticação interativa do `gh` CLI (`gh auth token`), que tem escopo bem mais amplo. Gere um PAT dedicado em `https://github.com/settings/tokens/new` (clássico, escopo `read:packages`) e guarde em `~/.env` sob a chave `GITHUB_PACKAGES_TOKEN` (nome agnóstico de projeto, reutilizável em outros repositórios). Antes de instalar ou construir:

```bash
source ~/.env && export GITHUB_TOKEN="$GITHUB_PACKAGES_TOKEN"
```

Em CI, o secret `GH_PACKAGES_TOKEN` (mesmo PAT, escopo `read:packages`) é injetado pelo workflow; nunca grave o valor no repositório.

### Instalação e Configuração

Execute os comandos a partir da raiz do repositório:

```bash
# Instalar dependências dos workspaces
npm install
```

Configure os alvos de log em `backend/targets.json` e, opcionalmente, o tamanho da página de Rewind/Fast Forward em `backend/config.json` (`{ "pageLines": 50 }`, limite 1–2000; ausente ou inválido usa o default). Ambos são montados read-only no container pelo `compose.yaml` e relidos a cada request. Caminhos relativos em `targets.json` são resolvidos a partir de `LOGZORD_LOG_ROOT`: no container o default é `/app` (onde o `compose.yaml` monta `wkr/`); fora dele, `npm run start:backend`/`dev:backend` definem a raiz do repo.

### Como Compilar

```bash
npm --workspace=frontend run build
```

### Como Executar

```bash
# Imagem publicada, com Podman e podman-compose
make run VERSION=1.2.58
make status
make stop
```

`make run` aceita versão com ou sem `v`, digest `sha256:…` ou `latest` (padrão).
Registre o digest de `make status` antes de trocar a imagem. Para rollback,
use `make run VERSION=sha256:…` com o digest anterior e confira `make status`.
Para testar em paralelo, use `LOGZORD_NAME=lzteste LOGZORD_PORT=19301` nos três comandos.
Os arquivos de configuração e logs continuam montados em leitura.

### Desenvolvimento e testes

Após `npm ci`, use `make dev`, `make test` e `make check` (lint e testes de ambos os pacotes, typecheck e build do frontend). `make build-local` compila a SPA. `make build` cria a imagem local com o token de leitura do GitHub Packages. Nenhum desses comandos publica.

## CI/CD

O contrato web em `delivery.json` usa um componente e uma imagem, ambos chamados `logzord`. Mantenha `versions/logzord.txt`, os três `package.json` e o lockfile sincronizados. A tag deve identificar uma revisão da `main` e corresponder à versão exata.

| Evento | Resultado em `delivery.yml` |
| :--- | :--- |
| PR, push na main ou disparo manual (inclusive sobre tag) | Valida contrato, versões, backend e frontend sem publicar. |
| Push de `vX.Y.Z-rc.N`, N positivo | Repete as validações, testa a imagem por digest e publica a versão completa e uma pré-release, preservando os aliases estáveis. |
| Push de `vX.Y.Z` | Após os mesmos testes, promove o digest para `vX.Y.Z`, `vX.Y`, `vX` e `latest` e cria a release. Versões anteriores à última release estável são recusadas. |

O build usa uma tag temporária `run-<id>-<tentativa>` em `ghcr.io/vagnernogueira/logzord`. O arquivo delivery-release.json da release registra a revisão e a imagem por digest. Para testar uma imagem já baixada, execute `make test-image COMPONENT=logzord OUTPUT=logzord VERSION=1.2.58 IMAGE=ghcr.io/vagnernogueira/logzord:v1.2.58`.

Configure `GH_PACKAGES_TOKEN`, `FRONTEND_HTTP_URL` e `FRONTEND_WS_URL` em **Settings > Secrets and variables > Actions**. O Dependabot não lê secrets de Actions: cadastre também `GH_PACKAGES_TOKEN` em **Settings > Secrets and variables > Dependabot**, senão os PRs dele falham no `npm ci`. `GITHUB_TOKEN` é fornecido automaticamente pelo GitHub Actions e não pode ser criado como secret do repositório:

| Secret | Valor |
| :--- | :--- |
| `GH_PACKAGES_TOKEN` | PAT com permissão `read:packages` para instalar dependências privadas |
| `GITHUB_TOKEN` | Token automático do GitHub Actions, usado para autenticar e publicar no GHCR; não criar manualmente |
| `FRONTEND_HTTP_URL` | `https://logzord.vagnernogueira.com/api` |
| `FRONTEND_WS_URL` | `wss://logzord.vagnernogueira.com/ws` |

As URLs do frontend são incorporadas na imagem durante o build via build-args; no build da imagem, o token é fornecido como build secret e não como build-arg.


## Documentação Adicional

| Documento | Descrição |
| :--- | :--- |
| [`_docs/ARCHITECTURE.md`](./_docs/ARCHITECTURE.md) | Hub arquitetural — visão, contratos e decisões centrais |
| [`_docs/PRD.md`](./_docs/PRD.md) | Requisitos do produto |
| [`AGENTS.md`](./AGENTS.md) | Contexto operacional do projeto (`CLAUDE.md` é symlink) |

### Node.js para desenvolvimento e CI

A versão exata está em `nodeVersion` na raiz de `delivery.json`. Com nvm, execute
`nvm install "$(node -p 'require("./delivery.json").nodeVersion')"` antes de
`make check`. Ao atualizar o contrato, confira a compatibilidade das dependências
e dos runners. O workflow verifica a versão antes dos testes e do empacotamento.
