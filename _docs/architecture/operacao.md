# Logzord — Operação

[Voltar à arquitetura](../ARCHITECTURE.md) · [Voltar ao README](../../README.md)

Use este guia para conferir o fluxo em uma instalação existente ou preparar um ambiente de teste.

**Fontes** — [Makefile](../../Makefile), [Compose](../../compose.yaml), [Dockerfile.logzord](../../Dockerfile.logzord), [Containerfile](../../Containerfile), [Nginx](../../nginx.conf) e [supervisord](../../supervisord.conf).

**Quando atualizar** — Revise os passos ao mudar alvos, portas, volumes, configuração do frontend, build, publicação ou verificação de saúde.

## Conferir a leitura na interface

Veja se a barra inferior indica **Conectado**. Selecione uma folha da árvore **Logs**. Se o contador não avançar, confira se a aba está em reprodução, limpe o filtro e verifique se o arquivo recebeu uma linha terminada por LF. O filtro afeta a exibição e a gravação no Quadro. O download da aba traz o arquivo do alvo.

## Amostra local

Em um checkout descartável de desenvolvimento, siga o [onboarding](../../README.md#guia-de-onboarding-para-desenvolvedores). O alvo **Standalone → Serviço de teste Z** lê `wkr/sample.log`. Use apenas uma amostra fictícia. Na raiz, acrescente a primeira linha antes de selecionar o alvo e as outras duas durante a pausa.

```bash
printf 'INFO início\n' >> wkr/sample.log
# Após pausar na interface
printf 'ERROR teste\nINFO fim\n' >> wkr/sample.log
```

Em um arquivo inicialmente vazio, o offset fica em 13 bytes na pausa e chega a 34 após a retomada. O filtro `ERROR` deixa uma linha visível.

Para geração contínua, `make log-gen` inicia [o gerador](../../wkr/generate-logs.sh) e `make stop-log-gen` o interrompe. `make reset-log-gen` esvazia a amostra. A opção `--reset` do script também trunca o arquivo antes de gerar linhas.

## Configuração

Configure os alvos de log em `backend/targets.json` e, opcionalmente, o tamanho da página de Rewind/Fast Forward em `backend/config.json` (`{ "pageLines": 50 }`, inteiros limitados a 1–2000, padrão 50). Ambos são montados read-only no container pelo `compose.yaml` e relidos a cada request. Caminhos relativos em `targets.json` são resolvidos a partir de `LOGZORD_LOG_ROOT`: no container o default é `/app` (onde o `compose.yaml` monta `wkr/`); fora dele, `npm run start:backend`/`dev:backend` definem a raiz do repo.

Em desenvolvimento, o Vite usa `VITE_API_URL` e `VITE_WS_URL`. Os padrões são `http://localhost:3001/api` e `ws://localhost:3001/ws`. Na imagem, o Nginx serve a SPA na porta 3001 e encaminha `/api/` e `/ws` ao Node na porta interna 3002. O supervisord mantém os dois processos.

## Imagem publicada

Use Podman, podman-compose, `curl` e `jq`. Confira a saúde com `make status` antes e depois de trocar uma instância existente.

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

`make build` constrói a imagem local usando `Dockerfile.logzord` e o [token de leitura do GitHub Packages](../../README.md#github-packages). Consulte `make help` para ver os parâmetros. Ao atualizar o Node em `delivery.json`, confira os runners e as dependências.

## CI/CD

O [workflow de entrega](../../.github/workflows/delivery.yml) usa os workflows reutilizáveis `validate.yml` e `release-web.yml`. O job de frontend instala o pacote privado e executa `make check-frontend` com o Node de `delivery.json`. Localmente, `make check` cobre os dois pacotes. No GitHub Actions, esse alvo concentra as verificações de versão, saúde e backend.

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
