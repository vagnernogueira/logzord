# Logzord — HTTP e WebSocket

[Voltar à arquitetura](../ARCHITECTURE.md) · [Voltar ao README](../../README.md)

O backend resolve cada identificador na árvore configurada. O cliente recebe texto e posições em bytes UTF-8.

**Fontes** — [Servidor](../../backend/src/app.js), [conexão](../../frontend/src/composables/useLogSocket.ts), [estado do leitor](../../frontend/src/composables/useLogStream.ts) e [tratamento dos blocos](../../frontend/src/lib/logChunks.ts).

**Quando atualizar** — Confira os dois lados em mudanças de rota, payload, codificação, rotação, retomada ou navegação. Mantenha o [ADR-001](../decisoes/ADR-001-resume-offset.md) como referência da decisão.

## Consultas HTTP

| GET | Resposta |
| --- | --- |
| `/api/config` | `{"pageLines":50}` por padrão |
| `/api/targets` | Árvore de grupos e alvos de `targets.json` |
| `/api/targets/:id/rotations` | Rotações do alvo, identificadas por data |
| `/api/targets/:id/download` | Anexo do alvo ou rotação, em gzip acima de 5 MiB |

Uma rotação usa `id::AAAA-MM-DD`. O servidor deriva o caminho do alvo cadastrado. No download, codifique o identificador como um segmento de URL.

## Exemplo de pausa e retomada

Para um alvo fictício `demo` cujo arquivo começa com `INFO início` e uma quebra de linha LF, as mensagens em `/ws` seguem esta sequência.

| Sentido | Mensagem |
| --- | --- |
| Cliente → servidor | `{"type":"START_STREAM","targetId":"demo","offset":0,"streamId":1}` |
| Servidor → cliente | `{"type":"LOG_CHUNK","content":"INFO início\n","offset":13,"streamId":1}` |
| Cliente → servidor | `{"type":"PAUSE_STREAM"}` |
| Cliente → servidor | `{"type":"START_STREAM","targetId":"demo","offset":13,"streamId":2}` |

O `í` ocupa dois bytes. O servidor retém bytes de caracteres UTF-8 incompletos e desconta esses bytes do offset enviado. O cliente retém o texto após a última quebra de linha e retoma no fim da última linha completa. A guarda de continuidade recorta o fragmento repetido. Ao trocar de aba, o cliente descarta o fragmento e mantém a posição da última linha completa.

`STREAM_END` sinaliza o fim da leitura atual. Enquanto a reprodução está ativa, o servidor verifica o crescimento do arquivo a cada segundo. Se o arquivo encolher, ajusta a posição ao novo tamanho e limpa os bytes pendentes. `PAUSE_STREAM` interrompe a leitura e o acompanhamento.

## Navegação e compatibilidade

- **Endpoint de conexão WebSocket:** o frontend conecta em `<origem>/ws` (antes, na raiz). O `WebSocketServer` do backend aceita upgrade só em `/ws` (`path`), limita mensagens a 64 KiB (`maxPayload`) e derruba por heartbeat ping/pong (30s) quem não responde (#30). `START_STREAM` com `targetId` não-string ou `offset` fora de inteiro seguro ≥ 0 (ausente = 0) recebe `ERROR` (`Invalid targetId`/`Invalid offset`, com o `streamId` quando enviado) — o protocolo de mensagens (`START_STREAM`, `PAUSE_STREAM`, `LOG_CHUNK`, `STREAM_END`, `ERROR`) não muda para clientes válidos.
- **Navegação temporal (história 5):** reposiciona por byte offset, sem timestamp. O tamanho da página é `pageLines` (linhas), lido de `backend/config.json` via `GET /api/config` (default 50, limite 1–2000, inteiro fora do intervalo é limitado às extremidades, valor não inteiro ou arquivo ausente/inválido usa 50). O cliente converte linhas em bytes pela média de bytes/linha do buffer (200B com buffer vazio) com folga de 2× e corta o resultado em N linhas.
  - **Rewind:** só cliente, sem mudar o protocolo. Lê `[X, inícioDoBuffer)` com `START_STREAM` em X, descarta a primeira linha parcial, envia `PAUSE_STREAM` ao alcançar o início do buffer e **prefixa** as N linhas mais próximas dele. Acima de 2000 linhas saem as mais novas e `currentWsOffset` recua até a última mantida (o Play relê o trecho cortado). Termina pausado.
  - **Fast Forward:** `START_STREAM` com `fromEnd` (bytes, opcional): o servidor começa em `max(offset, tamanho − fromEnd)`, nunca antes do offset do cliente. Sem salto, os chunks são anexados (vira Play); com salto, o cliente acumula a cauda até o `STREAM_END` e substitui o buffer pelas N últimas linhas. Segue tocando.
- **Guarda de continuidade:** o cliente mantém o byte esperado do próximo chunk (`expectedOffset`; nulo quando pausado). Um `LOG_CHUNK` é aceito se começa até esse byte e termina depois dele (a sobreposição é recortada); lacuna é descartada, exceto o salto do Fast Forward. Isso neutraliza chunks em voo de um stream anterior do mesmo alvo.
- **Identificação do stream (`streamId`):** `START_STREAM` aceita um `streamId` inteiro opcional, e o servidor o devolve em `LOG_CHUNK`, `STREAM_END` e `ERROR` daquele stream (o id é fixado na criação de cada leitura, então dados já lidos de um stream substituído saem com o id antigo). O cliente incrementa um contador a cada `START_STREAM` e descarta mensagens com outro id antes da guarda de continuidade; mensagens sem `streamId` seguem como antes. Isso elimina chunks em voo de outra aba e a leitura de um chunk antigo como o salto do Fast Forward (issue #24). Mudança aditiva e retrocompatível do contrato.
- **Reconexão automática:** `useLogSocket.ts` reconecta o WebSocket automaticamente após `close`/`error`, com espera fixa de 5s (`scheduleReconnect`), enquanto o `useLogStream` estiver montado (`shouldReconnect`). Ao reabrir a conexão, se `isPlaying` ainda estiver ativo o cliente reenvia `START_STREAM` com o último `currentWsOffset` conhecido — a retomada após reconexão segue o mesmo contrato de byte offset do Play/Pause manual (ver [ADR-001](../decisoes/ADR-001-resume-offset.md)).
