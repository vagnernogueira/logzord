# Logzord — Arquitetura

[Voltar ao README](../README.md) · [Guia de uso](#guia-de-uso-da-documentação) · [Estrutura](#5-estrutura-de-documentação) · [Mapa](#6-mapa-de-módulos) · [Contratos](#71-contratos-globais) · [Decisões](#72-decisões-arquiteturais-centrais) · [Histórico](#10-histórico-de-ondas-e-changelog)

## Guia de uso da documentação

Para acompanhar um arquivo, comece pelo [primeiro uso](../README.md#como-usar). Para alterar o sistema, identifique o domínio no mapa e confira o contrato de retomada antes de modificar o cliente ou o servidor.

## 1. Visão arquitetural

O monorepositório reúne uma SPA Vue 3 em TypeScript e um servidor Node.js em JavaScript. A imagem única reúne Nginx e Node. O servidor abre arquivos para leitura. O navegador guarda o Quadro de Análise por origem.

## 2. Tecnologias e integrações

| Camada | Escolha e finalidade |
| --- | --- |
| Interface | Vue 3, Vite e `@vagnernogueira/vsshellcode` para a interface reativa e o tema |
| Servidor | Node.js 24, Express 5 e `ws` para consultas e leitura incremental |
| Dados | Sistema de arquivos local ou montado para os logs, Dexie 4 sobre IndexedDB para gravações |
| Validação | ESLint, vue-tsc e Vitest nos workspaces npm |

## 3. Arquitetura do frontend

[App.vue](../frontend/src/App.vue) conecta a árvore, as abas e os comandos a `useLogStream` e `useRecording`. O leitor e a gravação usam o mesmo filtro. Veja a [composição da interface](./architecture/frontend.md#32-fluxo-de-dados).

## 4. Diagrama de arquitetura

```mermaid
flowchart LR
  UI[Vue] -->|gravação| DB[(IndexedDB)]
  UI <-->|HTTP e WebSocket| N[Nginx]
  N <-->|/api e /ws| S[Node.js]
  S -->|leitura| L[Arquivos de log]
```

## 5. Estrutura de documentação

O [PRD](./PRD.md) descreve os requisitos. As [decisões](./decisoes/) preservam as justificativas. Atualize o módulo quando sua implementação mudar e este guia quando um contrato atravessar domínios.

## 6. Mapa de módulos

- [Frontend](./architecture/frontend.md) — casca, abas, comandos, filtros e Quadro de Análise.
- [Streaming HTTP e WebSocket](./architecture/streaming.md) — consultas, leitura, navegação e reconexão.
- [Operação](./architecture/operacao.md) — configuração, logs de teste, imagem e publicação.

## 7. Contratos e decisões centrais

### 7.1 Contratos globais

A API fornece configuração, alvos, rotações e download. Em `/ws`, `START_STREAM` identifica o alvo e a posição em bytes. `LOG_CHUNK` devolve o texto e a posição final. `PAUSE_STREAM` interrompe a leitura. A retomada usa o fim da última linha completa. `STREAM_END` indica que a leitura alcançou o fim atual do arquivo. Falhas chegam como `ERROR`. O servidor devolve o `streamId` opcional para o cliente reconhecer respostas de leituras anteriores.

### 7.2 Decisões arquiteturais centrais

O [ADR-001](./decisoes/ADR-001-resume-offset.md) explica por que o cliente guarda a posição em bytes. A interface reutiliza os componentes e tokens do pacote privado do GitHub Packages. Cada aba mantém até 2.000 linhas em memória. As gravações ficam no IndexedDB e são compartilhadas pelas abas da mesma origem.

### 7.3 Limitações conhecidas

O cliente só mostra linhas completas. Um offset incorreto pode omitir ou repetir texto. O navegador pode liberar o espaço do IndexedDB sob pressão de armazenamento. Exporte o Quadro antes de limpar os dados do site ou fechar uma sessão privada.

## 8. Arquivos importantes

Para ajustar o filtro, use [lineMatcher.ts](../frontend/src/lib/lineMatcher.ts) e valide a exibição e a gravação com o mesmo exemplo. O modo padrão distingue maiúsculas e minúsculas.

```ts
import { makeLineMatcher } from '@/lib/lineMatcher'
const filtro = makeLineMatcher('ERROR', 'substring')
filtro.matches('ERROR teste') // true
filtro.matches('error teste') // false
```

Para revisar a leitura, acompanhe o percurso de [app.js](../backend/src/app.js) até [logChunks.ts](../frontend/src/lib/logChunks.ts) e [useLogStream.ts](../frontend/src/composables/useLogStream.ts).

## 9. Dependências Externas e Integrações

| Dependência | Tipo | Contato/Link | Criticidade | Introduzida na Onda |
| :--- | :--- | :--- | :--- | :--- |
| Filesystem (NFS/local) | Infraestrutura | — | Alta | Onda 1 |
| `@vagnernogueira/vsshellcode` `^1.6.1` | Shell Vue 3 | GitHub Packages (`npm.pkg.github.com`) | Alta no frontend | Onda 8 |
| GitHub Packages | Registry npm | `.npmrc` + `GITHUB_TOKEN`/PAT `read:packages` | Alta para instalação | Onda 8 |

## 10. Histórico de Ondas e Changelog

### 10.1 Registro de Ondas

- **Onda 1 - MVP**
  - **Principais Alterações Arquiteturais:** Estrutura inicial — frontend Vue 3, backend Node.js/Express, streaming de logs via WebSocket com controle por byte offset.
  - **ADRs Relacionados:** [ADR-001](./decisoes/ADR-001-resume-offset.md)

- **Onda 8 - Shell visual `vsshellcode`**
  - **Principais Alterações Arquiteturais:** Adoção de `@vagnernogueira/vsshellcode` como camada visual (title bar, activity bar, sidebar, tabs, status bar, command palette), em substituição ao layout próprio; tokens Tailwind/shadcn derivados das variáveis `--vscode-*`.
  - **ADRs Relacionados:** —

### 10.2 Changelog do Documento

- **Versão 1.1**
  - **Data:** 2026-03-30
  - **Autor:** IA
  - **Mudanças:** Adequação ao padrão de blueprints — adição de índice navegável, guia de uso, seções 7/8/9, reestruturação da seção 6 em 6.1/6.2/6.3, correção de links no mapa de módulos, remoção de emojis dos títulos.

- **Versão 1.2**
  - **Data:** 2026-04-01
  - **Autor:** IA
  - **Mudanças:** Documentação da refatoração do frontend — inclusão da estrutura de diretórios, dos componentes `AppSidebar`, `LogToolbar`, `LogViewer` e `StatusBar`, dos composables `useLogStream` e `useRecording`, dos tipos `Target` e `LogEntry`, do fluxo `App.vue` -> composables -> componentes e da integração com `shadcn-vue` e `radix-vue`.

- **Versão 1.3**
  - **Data:** 2026-04-01
  - **Autor:** IA
  - **Mudanças:** Documentação do fluxo de logs de teste locais — migração da lista de alvos para `backend/targets.json`, inclusão do gerador `wkr/generate-logs.sh`, do arquivo `wkr/sample.log`, do apoio do `Makefile` e atualização do diagrama para refletir a geração e consumo local dos logs.

- **Versão 1.4**
  - **Data:** 2026-08-20
  - **Autor:** IA
  - **Mudanças:** Registro da adoção do pacote `@vagnernogueira/vsshellcode` via GitHub Packages, do bridging de cor VS Code → Tailwind, da exigência futura de `read:packages` em CI e do destino humano do branch piloto local-only.

- **Versão 1.5**
  - **Data:** 2026-08-20
  - **Autor:** IA
  - **Mudanças:** Consolidação de frontend e backend em uma imagem única (ver issue #8). `Containerfile` único multi-stage substitui `backend/Containerfile`/`frontend/Containerfile`; Nginx passa a ser o único ponto de contato externo do container (porta 3001), servindo os estáticos do build e fazendo proxy reverso para o Node (porta interna 3002, não exposta), com `nginx.conf` e `supervisord.conf` novos. `compose.yaml` e `docker-publish.yml` passam a operar sobre um único serviço/imagem (`ghcr.io/vagnernogueira/logzord`). Endpoint de conexão WebSocket move de raiz para `/ws` (protocolo de mensagens inalterado).

- **Versão 1.6**
  - **Data:** 2026-08-21
  - **Autor:** IA
  - **Mudanças:** Auditoria de aderência doc-código. Criação do `ADR-001` (referenciado desde a v1.1 mas nunca escrito), documentação da reconexão automática de WebSocket (`useLogStream.ts`, implementada na demanda de 2026-04-01 e até então não registrada), atualização do diagrama de arquitetura (§4) para refletir o Nginx como ponto de entrada introduzido na v1.5, e complemento da estrutura de diretórios (§3.1) com `db/`, `lib/` e arquivos de teste existentes. Correção de link quebrado no `README.md` (apontava para `_docs/ia-context/` inexistente).

- **Versão 1.7**
  - **Data:** 2026-09-30
  - **Autor:** IA
  - **Mudanças:** Revisão para refletir a adoção do `vsshellcode` como visual. Remoção de `LogToolbar`/`ShellPanel` (inexistentes no código), inclusão do `ShellTitleBar` (filtro, play, record), do `lib/logTree.ts`, das abas por target, da árvore hierárquica com rotações e do endpoint `/api/targets/:id/rotations`; versão do pacote atualizada para `^1.1.8`; Onda 8 registrada no histórico.

- **Versão 1.8**
  - **Data:** 2026-11-07
  - **Autor:** IA
  - **Mudanças:** Pendências da auditoria (issue #22). Remoção do módulo morto `db/index.ts` (`LogzordDB`, nunca importado) e alinhamento do §3.1: `useRecording.ts` cria o próprio Dexie. Filtro com modo regex alternável (`lib/lineMatcher.ts`), substituindo o placeholder `/regex/` enganoso. Quadro de Análise assumido como persistente por browser (PRD ajustado), com `recordedCount` via `liveQuery` sincronizado entre abas e o despejo *best-effort* registrado em §7.3.

- **Versão 1.9**
  - **Data:** 2026-11-07
  - **Autor:** IA
  - **Mudanças:** Pendências condicionais (issue #24). Buffer de logs em `shallowRef` com uma atribuição por chunk, eliminando o O(n) por linha medido com o buffer cheio; virtualização descartada (§7.2). Export do Quadro paginado em partes de `Blob` (§7.2). `streamId` opcional no protocolo WebSocket (§7.1), removendo a limitação de chunks em voo de §7.3.

- **Versão 1.10**
  - **Data:** 2026-11-08
  - **Autor:** IA
  - **Mudanças:** Regra de UI: basear ao máximo no `vsshellcode` (componentes `Shell*`, depois `vscode-elements` empacotado) e usar implementação própria só onde a casca não cobrir, com codicons e tokens `--vscode-*` (§2, §3.4, §3.5, §7.2). shadcn-vue, radix-vue e `lucide-vue-next` passam a legado em migração (issue #28); controles padrão da title bar propostos na casca (vagnernogueira/vsshellcode#19).

- **Versão 1.11**
  - **Data:** 2026-11-08
  - **Autor:** IA
  - **Mudanças:** Layout alinhado à casca (issue #28): title bar com input e botões próprios 28×28 de codicons, views com `sidebar__section` próprio, Quadro com `vscode-button`/`vscode-badge`, codicon no `OFFSET`. Remoção de Tailwind (e do preflight que alterava o `line-height` da casca), shadcn-vue, radix-vue e `lucide-vue-next`; `style.css` passa a conter só os estilos `lz-*` e os tokens ausentes no tema (§2, §3.1, §3.3, §3.4, §3.5, §7.2, §8).

- **Versão 1.12**
  - **Data:** 2026-11-08
  - **Autor:** IA
  - **Mudanças:** vsshellcode `^1.4.0`: title bar usa `ShellTitleBarSearch`, `ShellTitleBarSearchToggle` e `ShellTitleBarAction` (vagnernogueira/vsshellcode#19) no lugar do input e dos botões próprios; removidos `.lz-filter*` e `.lz-icon-button*` de `style.css` (§2, §3.4, §3.5).

- **Versão 1.13**
  - **Data:** 2026-11-09
  - **Autor:** IA
  - **Mudanças:** `useLogStream` dividido (issue #40): transporte em `useLogSocket.ts`, parsing e guardas de offset em `lib/logChunks.ts` (puro), scroll no `LogViewer` via `defineExpose` (`LogViewport`) em vez de `document.getElementById`. `App.vue` usa `wsState` direto com `WebSocket.OPEN` (§3.1, §3.2, §7.1, §7.3).
