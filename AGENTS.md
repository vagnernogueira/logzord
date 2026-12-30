# Logzord — Contexto Operacional

> Fonte única de instruções operacionais. `CLAUDE.md` e `_docs/AGENTS.md` são symlinks para este arquivo.

Visualizador de logs em tempo real: SPA Vue 3 + backend Node.js (Express, `ws`) que faz streaming de arquivos de log, com play/pause e retomada por byte offset. Stack, arquitetura e contratos: `_docs/ARCHITECTURE.md`; onboarding: `README.md`.

## Regras

- Preservar o comportamento atual; operar no escopo mínimo da demanda.
- Ancorar cada afirmação em código ou documentação; declarar como suposição o que faltar.
- Mudar o protocolo WebSocket ou o contrato de API só com justificativa explícita. Contrato atual: `GET /api/config` (`{pageLines}`), `GET /api/targets`, `GET /api/targets/:id/rotations`, `GET /api/targets/:id/download` (anexo; `.gz` acima de 5MB); WebSocket em `/ws` (`START_STREAM` {`targetId`, `offset`, `fromEnd`?, `streamId`?} → `LOG_CHUNK` {content, offset} · `STREAM_END` · `ERROR`, com o `streamId` devolvido quando enviado; `PAUSE_STREAM`).
- Preferir a solução simples à abstração prematura.
- Tratar MCP como camada opcional: só declarar sucesso com evidência retornada (`context7`, `https://mcp.context7.com/mcp`, token por variável de ambiente).

**Conflito de fontes:** código-fonte > `_docs/ARCHITECTURE.md` > `README.md` > demais docs em `_docs/`. Em conflito, adotar a fonte de maior precedência e registrar a decisão no resultado.

## Frontend

O visual é a casca `@vagnernogueira/vsshellcode` (estilo VS Code); a fonte de verdade da composição é `frontend/src/App.vue` (§3 de `_docs/ARCHITECTURE.md` explica o desenho).

- Estender a UI pelos pontos da casca: view em `frontend/src/views.config.ts`, slot da title bar, item da status bar, comando em `frontend/src/commands.config.ts`. Componentes próprios ficam em `frontend/src/components/`.
- Basear a UI ao máximo no `vsshellcode`, nesta ordem: (1) componentes `Shell*` e classes de `shell.css`; (2) web components do `vscode-elements` empacotados na casca (`vscode-textfield`, `vscode-toolbar-button`, `vscode-button`, `vscode-icon`, `vscode-badge`…); (3) implementação própria só onde nenhum dos dois cobrir. Faltou um controle genérico na casca? Abrir issue em `vagnernogueira/vsshellcode` em vez de mantê-lo só aqui.
- Implementação própria usa só tokens `--vscode-*` (fonte única de cor) e codicons, com classes `lz-*` em `frontend/src/style.css`; o projeto não usa Tailwind, shadcn-vue/radix-vue nem `lucide-vue-next` (removidos na issue #28).
- Instalar o pacote exige `GITHUB_TOKEN` com escopo `read:packages` (procedimento no `README.md`).

## Validação

- Por pacote alterado, nesta ordem: `npm --workspace=<frontend|backend> run lint`, depois `run typecheck` (só frontend; `vue-tsc` sobre `tsconfig.json` e `tsconfig.spec.json`) e `run test`; ao fim, `npm --workspace=frontend run build` para mudanças de frontend.
- Imagem: `make build` valida que builda, sem subi-la.
- Verificar por build, lint e testes. Para o teste final de UX, use o Playwright instalado globalmente no SO (`playwright@1.65.0` via `npm i -g`, Node do nvm) e o Chromium headless correspondente (`chromium_headless_shell-1254` em `~/.cache/ms-playwright`):
  - O projeto não declara Playwright como dependência, então `npx playwright` resolve para o pacote global.
  - Script Node avulso que faz `require('playwright')`: rodar com `NODE_PATH="$(npm root -g)" node <script>`, guardando o script fora do repo, e chamar `chromium.launch()` sem `executablePath`.
  - Ao atualizar o pacote global, rodar `playwright install chromium` em seguida, porque cada versão do Playwright exige uma build de browser específica.
- Trabalhar em etapas quando a demanda for multi-fase.

## Deploy local

O VPS do Logzord é um ambiente de testes.

Use `make run VERSION=1.2.58` ou `make run VERSION=sha256:…` para ativar uma imagem publicada no GHCR. Sem versão, o padrão continua sendo `latest`. Registre `make status` antes e depois. Para rollback, repita o comando com o digest anterior. `make stop` para a instância sem remover volumes.

A versão final em deploy é acessível em https://logzord.vagnernogueira.com/.

O workflow `.github/workflows/delivery.yml` injeta as URLs HTTP e WS via secrets. `make build` produz a imagem local com os defaults de localhost. Não faça build no VPS para implantar.

## Entrega

Ao concluir uma implementação, entregar: resumo objetivo das mudanças · arquivos alterados · impactos · validações recomendadas · sugestão de commit message em inglês (conventional commits).

Formato por tipo de demanda:

| Demanda | Seções |
|---------|--------|
| Análise técnica | Resumo (1–3 linhas) · Evidências no projeto · Opções com trade-offs · Recomendação · Riscos e mitigação |
| Plano de implementação | Objetivo por etapa · Arquivos afetados · Mudanças previstas · Critérios de aceite · Riscos |
| Revisão e refatoração | Problemas encontrados · Melhorias aplicadas ou propostas · Compatibilidade e regressão potencial · Próximos ajustes |

Antes de entregar, confirmar cada item: fonte de maior precedência usada · conflitos documentais tratados · afirmações ancoradas no código atual ou marcadas como proposta · suposições explícitas · escopo respeitado · critérios de aceite verificáveis.

<!-- project-delivery:begin sha256=7b1c948e00f81007279819dfe6a2f8febb61e4731cf6eb5b32e9ad67b77d0369 -->
## Entrega por tag

Antes de mudar testes, build ou entrega, confira delivery.json e Makefile. Use [project-delivery](https://github.com/vagnernogueira/agent-skills/tree/main/skills/project-delivery) para atualizar o contrato e [ci-workflows](https://github.com/vagnernogueira/ci-workflows) para conferir o schema e os workflows reutilizáveis.

- Mantenha skills próprias no catálogo agent-skills com gerenciar-skills e skillctl. Preserve a separação entre a distribuição do produto e a instalação de skills nos clientes.

- Quando usar Node.js, defina `nodeVersion` exato em delivery.json e use essa versão na CI e no desenvolvimento. Evite instalar outro Node nas receitas. Registre `nodeUpdates` como `minor` para PRs de minor e patch, `patch` para correções na mesma série ou `manual` para desativar. Projetos sem Node omitem ambos.
- Em PRs automáticos do Node, confira o diff de `nodeVersion`, a compatibilidade e os testes nativos ou de imagem no GitHub. Mantenha a revisão antes da integração. Mudanças de major exigem decisão explícita. O atualizador não integra, cria tags nem publica.
- Use `make help` para descobrir os alvos. Documente cada alvo público no formato `alvo - descrição`. Registre a justificativa de cada job local fora deste bloco com `- delivery-exception nome-do-job - motivo técnico`.
- Desenvolva com `make dev`, rode `make test` e conclua com `make check`. Registre o ambiente e os resultados. Use `make build-local` para pacotes ou imagens sem publicação.
- PR e push direto na branch padrão validam. Siga git-workflow para integrar mudanças e preparar versões. Informe componente, versão, tag, SHA e saídas antes de publicar.
- Agrupe mudanças relacionadas em uma entrega. Antes da tag ou de repetir um job de publicação, confira a cota com project-delivery. Pause envios em caso de esgotamento.
- Somente uma tag autorizada publica. Confira a versão, a ancestralidade na branch padrão, os testes e todas as saídas do mesmo SHA. Preserve tags e assets existentes. Uma RC gera pré-release sem mover latest.
- Implante no VPS somente sob pedido separado, via make com versão explícita. Registre versão anterior, versão ativa, saúde e caminho de rollback. Preserve dados persistentes.
<!-- project-delivery:end -->

- delivery-exception frontend - O pacote privado vsshellcode exige autenticação para testar e compilar o frontend antes de publicar.
