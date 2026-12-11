# ProntoFix — Documentação da API REST

Grupo 04 · Gerada a partir do código da API (rotas, controladores, serviços e modelos) · 11 de dezembro de 2026

## Visão geral

A API é um servidor Node.js (Express) com MySQL. Todas as rotas recebem e devolvem JSON, exceto o envio de fotos (`multipart/form-data`) e as rotas que devolvem a imagem de uma foto. As rotas estão montadas na raiz do servidor (`app.use('/', routes)`), sem prefixo. Por omissão o servidor escuta na porta `3000` (variável `PORT`); no emulador Android a app usa `http://10.0.2.2:3000`, configurável com `--dart-define=API_URL=...`.

Há ainda duas rotas públicas de diagnóstico: `GET /health` devolve `{ "status": "ok" }` e `GET /health/db` confirma a ligação à base de dados (`{ "status": "ok", "ok": 1, "db": "prontofix" }`).

### Autenticação

As rotas protegidas exigem o cabeçalho:

```
Authorization: Bearer <token>
```

O token JWT é devolvido no registo e no login e expira ao fim de `JWT_EXPIRES_IN` (por omissão 1 dia). O seu conteúdo é `{ id, role, perfilId }`, onde:

- `id` é o id do utilizador;
- `role` é `cliente` ou `tecnico`;
- `perfilId` é o id na tabela `cliente` ou `tecnico` (é este que liga o utilizador aos pedidos).

A aplicação pode enviar o tipo como `Cliente`, `Prestador`, `Técnico`, etc. O servidor normaliza para `cliente` ou `tecnico`. O tipo `admin` nunca é criado pela API.

| Recurso | Caminho | Quem acede |
|---|---|---|
| Autenticação | `/auth` | Público (exceto `/auth/me`) |
| Categorias de serviço | `/categorias` | Público |
| Pedidos | `/pedidos` | Cliente e técnico (ver cada rota) |
| Prestadores | `/prestadores` | Só técnicos |
| Pagamentos | `/pagamentos` | Cliente e técnico |
| Perfil | `/perfil` | Qualquer utilizador autenticado |
| Diagnóstico | `/health`, `/health/db` | Público |

### Erros

Todos os erros têm o mesmo formato:

```json
{ "erro": "Mensagem legível" }
```

| Código | Significado |
|---|---|
| 400 | Dados em falta ou inválidos |
| 401 | Token em falta (`Token em falta`), inválido ou expirado (`Token inválido`), ou credenciais erradas |
| 403 | Papel sem permissão (`Sem permissão`) ou pedido de outra pessoa (`Sem acesso a este pedido`) |
| 404 | Recurso não encontrado (pedido, foto, utilizador) ou rota inexistente (`Rota não encontrada`) |
| 409 | Conflito de estado ou duplicado (ex.: email já registado, pedido já avaliado ou já pago, prazo da oferta terminado) |
| 413 | Foto com mais de 5 MB |
| 415 | Formato de foto não suportado (só JPEG, PNG ou WebP) |
| 500 | Erro interno (`Erro interno`) |

As rotas de `/perfil` nunca devolvem 401 por dados errados (por exemplo, palavra-passe atual errada dá 400), porque a app interpreta 401 como sessão expirada.

## Autenticação — `/auth`

### POST `/auth/register`

Cria o utilizador e o perfil (cliente ou técnico) na mesma transação. Devolve logo um token.

**Corpo**

| Campo | Tipo | Obrigatório | Notas |
|---|---|---|---|
| `nome` | string | Sim | |
| `email` | string | Sim | Validado e guardado em minúsculas |
| `password` | string | Sim | Mínimo 6 caracteres |
| `tipo` | string | Sim | `cliente`, `tecnico`, `técnico` ou `prestador` (sem distinguir maiúsculas) |
| `telefone` | string | Não | 6 a 19 algarismos ou espaços, com `+` opcional no início |
| `especialidade` | string | Só para técnicos | Tem de coincidir com o `nome` de uma categoria para o técnico receber pedidos |

**Resposta 201**

```json
{
  "token": "eyJhbGciOi...",
  "utilizador": { "id": 18, "nome": "Marta", "email": "marta@exemplo.pt", "tipo": "cliente" }
}
```

Erros: 400 (`Dados em falta ou tipo inválido`, `Email inválido`, palavra-passe curta, `Telefone inválido`, `Os técnicos têm de indicar a especialidade`); 409 (`Este email já está registado`).

### POST `/auth/login`

Corpo: `email` (obrigatório), `password` (obrigatório), `tipo` (opcional; se enviado e diferente do tipo da conta, devolve 401).

Resposta 200: igual à do registo (`token` + `utilizador`).

Erros: 400 (`Email e palavra-passe obrigatórios`); 401 (`Credenciais inválidas`).

### GET `/auth/me`

Rota protegida. Devolve o conteúdo do token: `{ id, role, perfilId, iat, exp }`. A app usa-a no arranque para confirmar que a sessão guardada ainda é válida.

## Categorias — `/categorias`

### GET `/categorias`

Pública: o registo do técnico precisa de escolher a especialidade antes de ter sessão. Lista as categorias por ordem alfabética.

**Resposta 200**

```json
[ { "id": 2, "nome": "Canalização", "preco_base": 45.0 } ]
```

## Pedidos — `/pedidos`

Todas as rotas exigem token. O papel exigido está indicado em cada rota.

### POST `/pedidos/estimativa` (cliente)

Calcula preço e tempo de chegada estimados antes de criar o pedido.

Corpo: `categoria_id`, `latitude` (−90 a 90), `longitude` (−180 a 180).

**Resposta 200**

```json
{ "preco_estimado": 52.45, "tempo_estimado_min": 10, "tempo_min": 7, "tempo_max": 15 }
```

O preço é `preco_base + km × 1,5 €` (arredondado a 2 casas), com `km` a distância em linha reta (Haversine) ao técnico livre mais próximo da categoria. O tempo vem de uma simulação de Monte Carlo (`utils/montecarlo.js`, 5000 simulações) que soma o tempo de arranque, o percurso (distância × fator de circuidade ÷ velocidade com distribuição normal truncada) e um atraso ocasional: `tempo_estimado_min` é a mediana (P50), `tempo_min` o percentil 10 e `tempo_max` o percentil 90, com mínimo de 5 minutos.

Se não houver técnico disponível, o preço é só o `preco_base` e os três tempos vêm a `null`.

Erros: 400 (`Categoria em falta`, `Categoria inválida`, `Localização em falta`, `Localização inválida`).

### GET `/pedidos/chegada?distancia_km=` (cliente)

Tempo que falta para o técnico chegar, dada a distância que ainda tem de percorrer. A app chama-a durante o acompanhamento, com a distância à última localização do técnico. Usa o mesmo modelo de Monte Carlo, sem o tempo de arranque e com mínimo de 1 minuto.

Resposta 200: `{ "tempo_min": 5 }`. Erro 400 (`distancia_km inválida`) se faltar, não for um número ou estiver fora de 0 a 500.

### POST `/pedidos/foto` (cliente)

Primeiro passo para anexar fotos a um pedido. Recebe **uma** foto em `multipart/form-data`, no campo `foto`, até 5 MB. O formato é verificado pelos primeiros bytes do ficheiro (JPEG, PNG ou WebP), e o ficheiro é guardado no servidor com um nome UUID gerado pelo servidor.

Resposta 201: `{ "ref": "5e0f6a3c-1b2d-4c8e-9a41-0d7c2b9e6f01.jpg" }`. A `ref` é depois enviada no campo `fotos` de `POST /pedidos`.

Erros: 400 (`Foto em falta (campo "foto")`, mais do que um ficheiro); 413 (`A foto excede o máximo de 5 MB`); 415 (`Formato inválido: use JPEG, PNG ou WebP`).

### POST `/pedidos` (cliente)

Cria o pedido. A estimativa é recalculada no servidor (o cliente não a envia), as fotos são registadas na mesma transação (tabelas `foto` e `foto_pedido`) e o sistema propõe logo o pedido ao técnico livre mais próximo da categoria (ver *Atribuição automática*).

**Corpo**

| Campo | Obrigatório | Notas |
|---|---|---|
| `categoria_id` | Sim | |
| `descricao` | Sim | |
| `morada` | Sim | |
| `latitude`, `longitude` | Sim | |
| `fotos` | Não | Lista de `ref` devolvidas por `POST /pedidos/foto`, no máximo 5 (`MAX_FOTOS_PEDIDO`) |

Resposta 201: objeto Pedido (ver abaixo, sem `codigo_qr`). Se houver técnico disponível, `estado` vem `atribuido`, com `tecnico_id` preenchido e `oferta_segundos` com o tempo que o técnico tem para aceitar; caso contrário fica `criado` e sem técnico, e a procura continua em segundo plano.

Erros: 400 (`Dados em falta`, localização inválida, categoria inválida, `Envie no máximo 5 fotos`, `Foto inválida ou expirada`).

### GET `/pedidos` (cliente)

Lista os pedidos do cliente autenticado, do mais recente para o mais antigo. Resposta 200: array de Pedido (sem `codigo_qr`).

### GET `/pedidos/:id` (cliente ou técnico)

Devolve um pedido. Só o cliente dono ou o técnico atribuído têm acesso. O técnico vê o `codigo_qr`; o cliente não.

Erros: 404 (`Pedido não encontrado`); 403 (`Sem acesso a este pedido`).

### GET `/pedidos/:id/fotos/:fotoId` (cliente ou técnico)

Devolve o ficheiro de uma foto do pedido (imagem, não JSON), só ao cliente dono ou ao técnico atribuído. Os caminhos vêm já prontos no campo `fotos` do Pedido.

Erros: 403; 404 (`Foto não encontrada`).

### GET `/pedidos/:id/prestador/foto` (cliente) e GET `/pedidos/:id/cliente/foto` (técnico)

Foto de perfil da outra parte do pedido (imagem). Só se obtém através de um pedido em que ambos participam. Os caminhos vêm nos campos `prestador_foto` e `cliente_foto` do Pedido, com `?v=<id>` para a cache ser renovada quando a foto muda.

Erros: 403; 404 (`Sem foto de perfil`).

### PATCH `/pedidos/:id/cancelar` (cliente)

Cancela o pedido se o estado for `criado`, `atribuido`, `a_caminho` ou `no_local`.

Resposta 200: Pedido atualizado.

Erros: 409 (`Este pedido já não pode ser cancelado`).

### POST `/pedidos/:id/chegada` (cliente)

O cliente confirma a chegada do técnico lendo o código QR que o técnico mostra.

Corpo: `{ "codigo": "<codigo_qr>" }`

Se o estado for `a_caminho` e o código estiver certo, o pedido passa a `no_local`. Resposta 200: Pedido atualizado.

Erros: 409 (`O prestador ainda não está a caminho`); 400 (`Código QR inválido`).

### POST `/pedidos/:id/pagamento` (cliente)

Regista o pagamento de um pedido concluído. O valor nunca vem da app: é o `preco_final` (ou, na falta dele, o `preco_estimado`).

Corpo: `{ "metodo": "MB Way" }` — aceita `MB Way`, `Cartão` ou `Dinheiro` (sem distinguir maiúsculas nem espaços). Na base de dados ficam como `MBWay`, `Cartao` e `Monetario`.

Resposta 201: Pedido atualizado (`pago: true`, `pagamento_metodo`, `pagamento_valor`, `pagamento_em`).

Erros: 409 (`Só se paga um pedido concluído`, `Este pedido já foi pago`, `Este pedido ainda não tem valor`); 400 (`Método de pagamento inválido (MB Way, Cartão ou Dinheiro)`).

### POST `/pedidos/:id/avaliacao` (cliente)

Corpo: `{ "estrelas": 1-5, "comentario": "opcional" }`

Só é possível com o pedido `concluido`, e uma única vez por pedido. Atualiza a `avaliacao_media` do técnico na mesma transação.

Resposta 201: `{ "mensagem": "Avaliação guardada" }`

Erros: 409 (`Só se avalia um pedido concluído`, `Este pedido já foi avaliado`); 400 (`Estrelas: de 1 a 5`).

### POST `/pedidos/:id/aceitar` (técnico)

O técnico a quem o pedido foi proposto aceita-o, dentro do prazo da oferta: `atribuido` → `a_caminho`, e a oferta passa a `aceite`. Resposta 200: Pedido atualizado (com `codigo_qr`).

Erros: 409 (`O tempo para aceitar este pedido terminou ou já não está disponível`); 403 se o pedido não for deste técnico.

### POST `/pedidos/:id/recusar` (técnico)

O técnico recusa a oferta: a oferta passa a `recusada` e o pedido volta a `criado`, sem técnico, para ser proposto ao técnico seguinte.

Resposta 200: `{ "mensagem": "Pedido recusado" }`

Erros: 409 (`Este pedido já não pode ser recusado`); 403.

### PATCH `/pedidos/:id/estado` (técnico)

**Corpo**

| Campo | Notas |
|---|---|
| `estado` | `em_curso` (só a partir de `no_local`) ou `concluido` (só a partir de `em_curso`) |
| `preco_final` | Opcional, só com `concluido`; número ≥ 0. Se omitido, usa o `preco_estimado` |

Ao concluir, grava também `concluido_em`. Resposta 200: Pedido atualizado.

Erros: 400 (`Estado inválido (usa em_curso ou concluido)`, `Preço final inválido`); 409 (`Não é possível passar a "<estado>" a partir de "<estado atual>"`).

## Prestadores — `/prestadores`

Todas as rotas exigem token com papel `tecnico`.

### GET `/prestadores/me/pedidos`

Lista os pedidos ativos do técnico (estados `atribuido`, `a_caminho`, `no_local` e `em_curso`), do mais recente para o mais antigo. Inclui `codigo_qr` e, nos pedidos `atribuido`, `oferta_segundos`.

### GET `/prestadores/me/historico`

Serviços já terminados do técnico (`concluido` ou `cancelado`), os mais recentes primeiro. Resposta 200: array de Pedido.

### GET `/prestadores/me/estatisticas`

Números do painel do técnico.

**Resposta 200**

```json
{
  "avaliacao_media": 4.5, "num_avaliacoes": 2,
  "servicos_concluidos": 3, "servicos_hoje": 1,
  "recebido_total": 135.0, "recebido_mes": 135.0, "recebido_hoje": 0,
  "taxa_aceitacao": 100
}
```

`taxa_aceitacao` é a percentagem de ofertas aceites entre as que o técnico aceitou, recusou ou deixou expirar (`null` enquanto não recebeu nenhuma). Os valores recebidos contam só pagamentos registados.

### PATCH `/prestadores/me/disponibilidade`

Corpo: `{ "disponivel": true }` (tem de ser booleano). Resposta 200: `{ "disponivel": true }`. Erro 400 (`"disponivel" tem de ser true ou false`).

### PATCH `/prestadores/me/localizacao`

Corpo: `{ "latitude": 38.7, "longitude": -9.1 }`. Resposta 200: as mesmas coordenadas. Erro 400 (`Localização inválida`).

A posição é guardada no utilizador (`uti_latitude`, `uti_longitude`) e `tec_localizacao_em` regista quando foi atualizada. Só técnicos disponíveis, com localização e sem pedido ativo entram na atribuição automática.

## Pagamentos — `/pagamentos`

### GET `/pagamentos` (cliente ou técnico)

Para o cliente, os pagamentos que fez; para o técnico, os que recebeu. Inclui o total.

**Resposta 200**

```json
{
  "total": 50.0,
  "pagamentos": [
    { "id": 1, "pedido_id": 1, "valor": 50.0, "metodo": "Cartão",
      "pago_em": "2026-12-09T12:16:15.000Z", "categoria": "Eletricidade",
      "cliente_nome": "João Silva", "prestador_nome": "Carlos Mendes" }
  ]
}
```

Erro: 403 para contas que não sejam de cliente nem de técnico.

## Perfil — `/perfil`

Todas as rotas exigem token (qualquer papel).

### GET `/perfil`

**Resposta 200**

```json
{ "id": 1, "nome": "João Silva", "email": "joao@email.com", "telefone": "912345678",
  "tipo": "cliente", "morada": "Rua das Flores, Lisboa", "especialidade": null,
  "foto": null }
```

`foto` é o caminho `/perfil/foto?v=<id>` da foto de perfil, ou `null` se não tiver.

### PATCH `/perfil`

Corpo: `nome` (obrigatório, até 120 caracteres), `telefone` (opcional) e, só para clientes, `morada` (opcional, até 255 caracteres; se omitida não é alterada). Resposta 200: perfil atualizado.

Erros: 400 (`Indique o nome (até 120 caracteres)`, `Telefone inválido`, morada demasiado longa).

### GET `/perfil/foto` · PUT `/perfil/foto` · DELETE `/perfil/foto`

- `GET` devolve a imagem da foto de perfil (404 `Sem foto de perfil`).
- `PUT` define a foto (multipart, campo `foto`, mesmas regras de `POST /pedidos/foto`). Fica só a mais recente: as anteriores são apagadas da base de dados e do disco. Resposta 200: perfil atualizado.
- `DELETE` apaga a foto de perfil por completo (RGPD: direito ao apagamento). Resposta 200: perfil atualizado.

A foto de perfil é guardada na tabela `foto` (dono em `fot_uti_id`), como as fotos dos pedidos, mas sem ligação em `foto_pedido`.

### POST `/perfil/palavra-passe`

Corpo: `{ "atual": "...", "nova": "..." }`. Resposta 200: `{ "mensagem": "Palavra-passe alterada" }`.

Erros: 400 (dados em falta, nova com menos de 6 caracteres, nova igual à atual, `A palavra-passe atual está errada`).

## Atribuição automática

Quando um pedido é criado, o servidor propõe-no ao técnico livre mais próximo da categoria, criando uma oferta na tabela `pedido_oferta`. O pedido passa a `atribuido` e o técnico tem `OFERTA_TIMEOUT_S` segundos (por omissão 60) para o aceitar. Cada técnico só recebe cada pedido uma vez, e a oferta e o pedido são alterados na mesma transação, com bloqueio do técnico para que nunca lhe sejam propostos dois pedidos ao mesmo tempo.

Em segundo plano, a cada `ATRIBUICAO_INTERVALO_S` segundos (por omissão 5), o serviço de atribuição:

1. marca como `expirada` as ofertas cujo prazo acabou e devolve esses pedidos a `criado`;
2. cancela os pedidos que estão há mais de `PROCURA_MAX_MIN` minutos sem técnico (por omissão 15; `0` desliga);
3. volta a procurar técnico para todos os pedidos em `criado`, excluindo quem já recusou ou deixou expirar a oferta.

## Ciclo de vida do pedido

| De | Para | Quem | Rota |
|---|---|---|---|
| (novo) | `criado` | Cliente | `POST /pedidos` |
| `criado` | `atribuido` | Sistema | Oferta ao técnico livre mais próximo |
| `atribuido` | `a_caminho` | Técnico | `POST /pedidos/:id/aceitar` (dentro do prazo) |
| `atribuido` | `criado` | Técnico / Sistema | `POST /pedidos/:id/recusar` ou oferta expirada |
| `a_caminho` | `no_local` | Cliente | `POST /pedidos/:id/chegada` (código QR) |
| `no_local` | `em_curso` | Técnico | `PATCH /pedidos/:id/estado` |
| `em_curso` | `concluido` | Técnico | `PATCH /pedidos/:id/estado` |
| `criado`, `atribuido`, `a_caminho`, `no_local` | `cancelado` | Cliente | `PATCH /pedidos/:id/cancelar` |
| `criado` | `cancelado` | Sistema | Mais de `PROCURA_MAX_MIN` minutos sem técnico |

Depois de `concluido`, o cliente pode pagar (`POST /pedidos/:id/pagamento`) e avaliar (`POST /pedidos/:id/avaliacao`), por qualquer ordem e uma única vez cada.

As transições são atómicas: o `UPDATE` só altera se o estado atual for um dos permitidos, e devolve 409 caso contrário.

## Objeto Pedido

| Campo | Descrição |
|---|---|
| `id`, `cliente_id`, `categoria_id`, `tecnico_id` | Identificadores (`tecnico_id` é `null` até haver atribuição) |
| `descricao`, `morada` | Dados do pedido |
| `latitude`, `longitude` | Local do serviço |
| `estado` | Ver ciclo de vida |
| `preco_estimado`, `tempo_estimado_min` | Estimativa calculada no servidor (tempo = mediana da simulação) |
| `preco_final`, `concluido_em` | Preenchidos ao concluir |
| `codigo_qr` | UUID; só visível para o técnico |
| `criado_em` | Data de criação |
| `oferta_segundos` | Segundos que o técnico ainda tem para aceitar (só com oferta pendente; senão `null`) |
| `categoria`, `cliente_nome` | Nomes associados |
| `cliente_telefone`, `prestador_telefone` | Só preenchidos nos estados `a_caminho`, `no_local` e `em_curso`; senão `null` |
| `prestador_nome`, `prestador_avaliacao` | Nome e média do técnico (`null` sem técnico) |
| `prestador_num_avaliacoes`, `prestador_servicos` | Número de avaliações e de serviços concluídos do técnico |
| `prestador_latitude`, `prestador_longitude` | Última localização do técnico, útil para o mapa |
| `fotos` | Lista de caminhos `/pedidos/:id/fotos/:fotoId`, pela ordem de envio |
| `prestador_foto`, `cliente_foto` | Caminho da foto de perfil de cada parte, ou `null` |
| `estrelas`, `avaliacao_comentario` | Avaliação do cliente (`null` se ainda não avaliou) |
| `pago`, `pagamento_metodo`, `pagamento_valor`, `pagamento_em` | Estado do pagamento (`pagamento_metodo`: `MB Way`, `Cartão` ou `Dinheiro`) |

## Configuração (`.env`)

| Variável | Obrigatória | Por omissão | Uso |
|---|---|---|---|
| `DB_HOST`, `DB_USER`, `DB_NAME` | Sim | | Ligação ao MySQL |
| `DB_PORT`, `DB_PASSWORD` | Não | `3306`, vazio | Ligação ao MySQL |
| `JWT_SECRET` | Sim | | Assinatura dos tokens |
| `JWT_EXPIRES_IN` | Não | `1d` | Validade do token |
| `PORT` | Não | `3000` | Porta do servidor |
| `OFERTA_TIMEOUT_S` | Não | `60` | Prazo para o técnico aceitar |
| `PROCURA_MAX_MIN` | Não | `15` | Tempo máximo à procura de técnico (`0` = sem limite) |
| `ATRIBUICAO_INTERVALO_S` | Não | `5` | Intervalo da procura em segundo plano |
| `MAX_FOTOS_PEDIDO` | Não | `5` | Fotos por pedido |
| `UPLOADS_DIR` | Não | `backend/uploads` | Pasta das fotos |

## Problemas encontrados no código

Os quatro problemas da versão anterior (`routes/index.js`, nome do controlador de pedidos, `prestadores.controller.js` em falta e `config/` em falta) estão resolvidos. Nesta versão encontrou-se o seguinte:
1. **Fotos enviadas e não usadas ficam no disco.** Uma foto carregada com `POST /pedidos/foto` mas nunca incluída num pedido (por exemplo, se o cliente desistir) não é apagada.
2. **Contas `admin`.** Podem fazer login (o token fica com `perfilId: null`), mas nenhuma rota da API lhes dá acesso a pedidos ou pagamentos; só `/auth/me`, `/categorias` e `/perfil` funcionam.

### Notas de comportamento

- Para um técnico receber pedidos, a especialidade tem de ser igual ao nome da categoria.
- O `codigo_qr` é gerado no servidor com `crypto.randomUUID()`.
- Os nomes das fotos são gerados pelo servidor e validados por expressão regular antes de qualquer acesso ao disco, o que impede *path traversal*. Os ficheiros só são servidos por rotas autenticadas.
- Os modelos (`src/models`) são o único sítio que conhece os nomes das colunas com prefixo (`ped_*`, `uti_*`, …); as respostas da API usam os nomes sem prefixo descritos acima.
