# Logzord — Frontend

[Voltar à arquitetura](../ARCHITECTURE.md) · [Voltar ao README](../../README.md)

A interface organiza as abas, a leitura, os filtros e a gravação no Quadro de Análise.

**Fontes** — [App.vue](../../frontend/src/App.vue), [composables](../../frontend/src/composables/), [filtro](../../frontend/src/lib/lineMatcher.ts) e [componentes](../../frontend/src/components/).

**Quando atualizar** — Revise este guia ao mudar a casca, os atalhos, o estado das abas, o filtro ou a persistência do Quadro.

A interface é uma casca estilo VS Code fornecida por `@vagnernogueira/vsshellcode` (decisão de adoção: ver [§7.2](../ARCHITECTURE.md#72-decisões-arquiteturais-centrais)), que substituiu o layout próprio anterior (`AppSidebar`, `LogToolbar`, `StatusBar` ad-hoc). `App.vue` orquestra a casca e dois composables de estado; o conteúdo específico do Logzord vive em views de sidebar e no `LogViewer`. Contratos de UI são explícitos por props e eventos.

## 3.1 Organização de diretórios

```filesystem
frontend/src/
├── App.vue
├── App.spec.ts
├── commands.config.ts
├── views.config.ts
├── main.ts
├── style.css
├── components/
│   ├── AnalysisSection.vue
│   ├── LogViewer.vue
│   ├── TargetsSection.vue
│   └── TargetsSection.spec.ts
├── composables/
│   ├── useLogSocket.ts
│   ├── useLogStream.ts
│   ├── useLogStream.spec.ts
│   ├── useRecording.ts
│   ├── useSidebarWidth.ts
│   └── useTheme.ts
├── lib/
│   ├── gzip.ts
│   ├── lineMatcher.ts
│   ├── logChunks.ts
│   ├── logTree.ts
│   └── syntaxHighlight.ts
└── types/
    └── index.ts
```

`useRecording.ts` cria o próprio Dexie/IndexedDB (`LogzordAnalysisDB` v2, tabela `recordedLogs` indexada só pela chave `++id`). `lib/lineMatcher.ts` (`makeLineMatcher`) é a fonte única do critério de filtro, usada pela tela (`filteredLogs`) e pelo Quadro (`recordLines`). `lib/syntaxHighlight.ts` escapa e realça uma linha uma única vez, ao criar a `LogEntry` (campo `html`, lido pelo `LogViewer` via `v-html`); o id da entrada é um contador monotônico. `lib/logChunks.ts` concentra, sem Vue nem DOM, o parsing de `LOG_CHUNK` (`splitLines`, recorte por bytes UTF-8) e as guardas de offset da navegação (`routeChunk` sobre `NavigationState`/`expectedOffset`, §7.1). `lib/logTree.ts` busca nós na árvore de targets (`findTargetById`, `firstTarget`) e a converte para `ShellTreeNode` (`toShellTreeNodes`). Testes de componente ficam colocados junto ao arquivo testado (`*.spec.ts`); testes de integração do backend ficam em `backend/src/__tests__/integration/`.

## 3.2 Fluxo de dados

- `App.vue` instancia `useLogStream(logViewer)` e `useRecording()` e conecta os dois por meio de `setOnLogEntries(...)` (um callback por chunk com todas as suas linhas). `logViewer` é o template ref do `LogViewer`, que expõe `isAtBottom`/`scrollToBottom`/`scrollToTop` (`LogViewport`, `defineExpose`): o composable decide quando rolar sem acessar o DOM (issue #40).
- `useLogStream` busca a árvore de targets `tree` (`GET /api/targets`) e as rotações sob demanda (`GET /api/targets/:id/rotations`), baixa o log da aba em foco (`downloadLog` → `GET /api/targets/:id/download`, que o backend entrega como anexo e comprime em `.gz` por stream acima de 5 MiB — CA5), mantém `selectedTarget`, `isPlaying`, `filterText`, `filteredLogs` e `currentWsOffset`, e controla o stream por WebSocket (protocolo, estado por aba e navegação); o transporte — conexão, reconexão e `wsState` — fica em `useLogSocket.ts`. Também lê `pageLines` de `GET /api/config` e implementa a navegação da história 5 (`rewind`, `fastForward`; ver §7.1).
- `useRecording` encapsula a persistência local via Dexie/IndexedDB (Quadro compartilhado entre abas; `recordedCount` via `liveQuery`) e expõe `isRecording`, `recordedCount`, `recordError`, `toggleRecord`, `recordLines` (um `bulkAdd` por chunk; falha vira log + `recordError`, exibido na view de Análise), `clearRecord` e `exportRecord` (`.txt`, ou `.txt.gz` via `CompressionStream` nativo acima de 5 MiB — CA5; `lib/gzip.ts`).
- `App.vue` compõe a casca com `ShellTitleBar`, `ShellActivityBar`, `ShellSidebar`, `ShellTabs`, `ShellStatusBar` e `ShellCommandPalette`, todos de `@vagnernogueira/vsshellcode/vue`, e registra atalhos com `useShellKeybindings`. `ShellPanel` não é usado: o painel inferior foi removido da UI (`togglePanel` em `App.vue` é um stub exigido por `useShellKeybindings`).
- A sidebar é redimensionável pelo sash da casca (vsshellcode#20): `App.vue` liga `v-model:width` a `useSidebarWidth`, que guarda a largura em `localStorage` (`logzord-sidebar-width`); duplo clique no sash volta ao padrão de 260px.
- `views.config.ts` declara as views `TargetsSection` (id `targets`, título "Logs") e `AnalysisSection` (id `analysis`); a `ShellActivityBar` seleciona a view ativa e `ShellSidebar` renderiza o componente correspondente com as props de `ViewPropsContext`.
- Cada target selecionado abre uma aba em `ShellTabs` (`openTargetIds`); fechar a aba ativa seleciona a última restante, e fechar a última aba limpa a seleção (`clearTarget`).
- Estado por aba em `useLogStream.ts`: play, filtro (texto + modo), logs e offset de retomada. Voltar a uma aba continua do offset salvo, sem reler o arquivo nem regravar no Record; fechar a aba descarta esse estado (`forgetTarget`).
- `commands.config.ts` alimenta a `ShellCommandPalette`; `App.vue` mapeia cada id de comando para um handler (`commandHandlers`).
- `LogEntry` e os tipos da árvore (`LogTreeNode`, `LogTreeTarget`, `LogRotation`) ficam em `frontend/src/types/index.ts`.

## 3.3 Componentes de interface

- **Title bar (`ShellTitleBar`, slots em `App.vue`):** ícone `codicon-output`; campo de filtro com toggle de regex (padrão substring; ambos case-sensitive; regex inválida não casa nada e marca o campo com o erro), botão play/pause, botões rewind/fast-forward (também nos comandos `stream-rewind`/`stream-fast-forward`; Rewind desabilitado com o buffer no início do arquivo) e toggle de gravação. Filtro e toggle de regex usam `ShellTitleBarSearch`/`ShellTitleBarSearchToggle`; as ações usam `ShellTitleBarAction` (28×28, mesmos codicons de `commands.config.ts`, tooltip por `title` nativo; gravação com `pressed` e a classe `lz-recording`).
- **Status bar (`ShellStatusBar`):** estado da conexão WebSocket (esquerda) e `OFFSET` corrente em bytes com `codicon-symbol-ruler` (direita).
- Cada view da sidebar renderiza o próprio `sidebar__section`/`sidebar__title`.
- `TargetsSection.vue` (sidebar) exibe a árvore hierárquica de targets com rotações sob demanda.
- `AnalysisSection.vue` (sidebar) mostra o `Quadro de Análise`, com ações de exportação e limpeza do buffer gravado.
- `LogViewer.vue` (área do editor) renderiza o fluxo filtrado, aplica destaque simples por conteúdo e mostra estados vazios quando não há logs.

## 3.4 Dependências de UI

- **Regra:** a UI se baseia ao máximo no `vsshellcode`, nesta ordem: (1) componentes `Shell*` e classes de `shell.css`; (2) web components do `vscode-elements` 2.5.1 empacotados na casca e registrados por `js/vscode-elements.js` (`vscode-textfield`, `vscode-toolbar-button`, `vscode-button`, `vscode-icon`, `vscode-badge`, `vscode-divider`…); (3) implementação própria em `frontend/src/components/` só onde nenhum dos dois cobrir, com codicons e tokens `--vscode-*`. Um controle genérico que falte na casca vira issue no `vsshellcode` (ex.: controles padrão da title bar, vagnernogueira/vsshellcode#19).
- **Ícones:** codicons (`css/codicon.css` da casca) em toda a UI.
- **Uso atual:** `AnalysisSection.vue` usa `vscode-button` e `vscode-badge`; `vite.config.ts` declara as tags `vscode-*` como custom elements. O atributo `icon` dos web components (`vscode-icon`) exige um `<link id="vscode-codicon-stylesheet">` que o app não tem; o codicon vai como `<span class="codicon …">` no slot.
- **Implementação própria (classes `lz-*` em `frontend/src/style.css`):** o filtro e as ações da title bar vêm da casca desde a 1.4.0 (vagnernogueira/vsshellcode#19); fica aqui só a cor de gravação (`lz-recording`). Também são próprios o rodapé de rotações da `TargetsSection` (itens de lista de 22px) e o `LogViewer`.
- **Sem Tailwind:** shadcn-vue, radix-vue, `lucide-vue-next` e Tailwind foram removidos na issue #28; sem o preflight, a casca fica com `line-height: normal`.

## 3.5 Shell oficial, registry e tema

- `frontend/package.json` depende de `@vagnernogueira/vsshellcode` na faixa `^1.6.1`.
- O pacote é consumido pelo registry do GitHub Packages. O `.npmrc` na raiz do workspace direciona o escopo `@vagnernogueira` para `https://npm.pkg.github.com` e usa `${GITHUB_TOKEN}` como token de instalação; nenhum token é versionado. O `make build` grava o token em um arquivo temporário com permissões restritas e o monta como segredo apenas durante o build do frontend; o token não é interpolado no Compose nem persistido em uma layer da imagem.
- `frontend/src/main.ts` importa `css/theme.css`, `css/shell.css`, `css/codicon.css` e `js/vscode-elements.js` de `@vagnernogueira/vsshellcode` antes de `frontend/src/style.css`.
- As variáveis `--vscode-*` do `theme.css` da casca são a fonte única de cor. `frontend/src/style.css` só completa os tokens que o tema não define (`editorWarning`/`editorInfo` para o realce de níveis, `button-secondary*` e `badge-*` para os `vscode-elements`), com os valores Dark+ em `:root`/`[data-theme="dark"]` e Light+ em `[data-theme="light"]`.
O piloto `pilot/vsshellcode-integration` precedeu a adoção do pacote oficial.

## Estado e persistência

- **Persistência do Quadro de Análise:** o Quadro (`LogzordAnalysisDB`) persiste no IndexedDB do browser, é compartilhado entre as abas da mesma origem e só zera pelo botão Limpar ou pela limpeza dos dados do site (decisão de produto, issue #22). `recordedCount` vem de `liveQuery` do Dexie, que reemite a contagem a cada escrita, inclusive de outra aba. Não se chama `navigator.storage.persist()`: evita o prompt de permissão do Firefox, ao custo de o storage ser *best-effort* (ver §7.3). O export lê o Quadro em páginas de 10 mil linhas pela chave primária e monta o arquivo como `Blob` em partes, sem string única em memória (issue #24); a regra de gzip acima de 5 MiB segue valendo.
- **Buffer de logs:** até 2000 linhas por aba em `shallowRef`, substituído inteiro uma vez por `LOG_CHUNK` (entradas imutáveis; mutar no lugar não dispara reatividade). Sem virtualização: a medição da issue #24 mostrou que o custo vinha do `push`+`shift` por linha no array reativo (O(n) por linha com o buffer cheio), não do DOM.
