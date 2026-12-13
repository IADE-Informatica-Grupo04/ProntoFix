# ProntoFix - Relatório Final

**Universidade Europeia | IADE - Faculdade de Design, Tecnologia e Comunicação.**

Licenciatura em Engenharia Informática | 3º semestre | 2026-2027 | Projeto Multidisciplinar | **Grupo 04**

- **Repositório:** <https://github.com/IADE-Informatica-Grupo04/ProntoFix>
- **Mock-ups Figma:** [ProntoFix – Figma](https://www.figma.com/design/HrEaTVDkBjhdbS3D8eG3up/ProntoFix)
- **GitHub Projects:** <https://github.com/orgs/IADE-Informatica-Grupo04/projects/1>

### Integrantes do Grupo

| Nome        | N.º de estudante | Área principal      |
|-----------------|----------------------|-------------------------|
| Emanuel Jacinto | 20251741             | API REST e revisão      |
| Márcio Nhanga   | 20252075             | Base de dados           |
| Narciso Correia | 20251969             | Interface e usabilidade |
| Paulo Tibúrcio  | 20252415             | Aplicação Flutter       |

## 2. Contribuição de cada elemento

Percentagem do contributo de cada elemento em cada tarefa principal.

| Tarefa                                       | Emanuel Jacinto | Márcio Nhanga | Narciso Correia | Paulo Tibúrcio |
|--------------------------------------------------|---------------------|-------------------|---------------------|--------------------|
| Gestão do projeto (GitHub Projects, planeamento) | 25 %                | 20 %              | 35 %                | 20 %               |
| Análise, requisitos e casos de utilização        | 25 %                | 25 %              | 25 %                | 25 %               |
| Design UI/UX e usabilidade (Figma, Style Guide)  | 10 %                | 10 %              | 65 %                | 15 %               |
| Base de dados (modelo ER, SQL, BD Report)        | 25 %                | 45 %              | 5 %                 | 25 %               |
| API REST (Node.js + Express)                     | 60 %                | 10 %              | 15 %                | 15 %               |
| Aplicação Flutter                                | 35 %                | 5 %               | 15 %                | 45 %               |
| Matemática Discreta (Haversine, Monte Carlo)     | 35 %                | 35 %              | 15 %                | 15 %               |
| Documentação, poster e vídeo                     | 15 %                | 25 %              | 30 %                | 30 %               |

## 3. A app e o problema

O ProntoFix é uma aplicação móvel para pedir reparações urgentes ao domicílio (canalização, eletricidade, serralharia e outras categorias). O cliente descreve o problema, junta fotografias e é localizado por GPS. Antes de confirmar, vê o preço estimado e o tempo de chegada.

Numa emergência doméstica (um cano rebentado, uma falha de luz, uma porta trancada) é difícil encontrar depressa um profissional de confiança, com preço claro e hora de chegada previsível. Hoje isso passa por pesquisas, chamadas sucessivas e orçamentos que chegam tarde.

A pesquisa de utilizadores da UC de Interfaces e Usabilidade (13 clientes e 9 prestadores inquiridos) mostrou que **a confiança pesa mais do que a rapidez**: 8 dos 13 clientes apontaram a confiança e a qualidade como a maior dificuldade. Do lado dos prestadores, 6 em 9 dão prioridade ao pagamento garantido e rápido.

## 4. Objetivos e motivação

As plataformas existentes em Portugal são generalistas (Oscar) ou funcionam por pedido de orçamentos (Zaask, Habitissimo), um modelo que não serve urgências. O objetivo geral foi ligar o cliente ao prestador disponível mais próximo de forma **rápida, transparente e verificável**.

Os seis objetivos específicos da proposta foram cumpridos: (1) pedido urgente em três passos; (2) preço e chegada antes de confirmar, com a chegada por Monte Carlo; (3) atribuição ao prestador livre mais próximo, por ofertas de 60 s; (4) acompanhamento no mapa e chegada confirmada por QR lido com a câmara; (5) preço final, pagamento simulado, histórico e avaliação; (6) painel próprio para o prestador.

**Objetivos académicos:** integrar as cinco UCs do semestre; aplicar MVC e REST com MySQL; trabalhar com metodologia ágil (Scrum), GitHub e GitHub Projects; cumprir o RGPD usando apenas dados fictícios.

## 5. Público-alvo

**Clientes:** pessoas que precisam de uma reparação urgente em casa (arrendatários, famílias, pessoas mais velhas). **Prestadores:** canalizadores, eletricistas, serralheiros e outros profissionais independentes que querem pedidos próximos e pagamento garantido. As personas Marta Gonçalves (cliente, 24 anos) e Rui Pereira (canalizador, 45 anos) estão descritas no relatório da Fase 1 de Interfaces e Usabilidade (`ProntoFix_Relatorio_Fase1.pdf`).

## 6. Pesquisa de mercado

O diferencial do ProntoFix não é só a rapidez: é sobretudo a confiança (prestador avaliado, preço claro, chegada verificada).

| Aplicação              | Oscar      | Zaask · Habitissimo | ProntoFix            |
|------------------------|----------------|-------------------------|--------------------------|
| Foco em urgências      | Parcial        | Não                     | **Sim (core)**           |
| Preço                  | Fixo           | Orçamentos              | **Estimativa à partida** |
| Acompanhamento         | Não confirmado | Não                     | **Mapa em tempo real**   |
| Confirmação de chegada | Não confirmado | Não                     | **QR Code no local**     |

## 7. Descrição da solução implementada

### 7.1 Descrição genérica

O ProntoFix tem três camadas: uma app Flutter com área de cliente e de prestador, uma API REST em Node.js e Express com autenticação JWT, e uma base de dados MySQL com 10 tabelas. Todos os dados são fictícios, em respeito pelo RGPD.

A versão final cumpre o fluxo completo, do pedido à avaliação: GPS e morada automática, fotografias do problema, estimativa de preço e de chegada (Monte Carlo), atribuição por ofertas com prazo, mapa com a posição do prestador, QR Code lido com a câmara, pagamento simulado guardado na BD e avaliação. O prestador tem um painel próprio com disponibilidade, pedidos, histórico, recebimentos e estatísticas.

### 7.2 Enquadramento nas unidades curriculares

- **Programação de Dispositivos Móveis:** app Flutter (19 ecrãs) e API REST em Node.js, com GPS, mapa, câmara e sessão segura.
- **Bases de Dados:** modelo com 10 tabelas, `create.sql`, `populate.sql`, `queries.sql` e BD Report.
- **Interfaces e Usabilidade:** pesquisa, personas, avaliação heurística, Style Guide aplicado na app, mockups e testes de usabilidade.
- **Redes e Comunicação de Dados:** arquitetura cliente-servidor HTTP/JSON com token JWT.
- **Matemática Discreta:** distância de Haversine e método de Monte Carlo para o tempo de chegada.

### 7.3 Requisitos técnicos finais

A app corre em Android com GPS e câmara (telemóvel físico ou emulador), com permissões pedidas no momento de uso. O servidor usa Node.js com Express 5 na porta 3000, configurado no `.env`, e a base MySQL 8 cria-se com `create.sql` e `populate.sql`. App e servidor seguem MVC e REST, com módulos separados.

As regras de negócio e os métodos numéricos que a solução implementa são estes:

**Preço estimado.** `preço = preço base da categoria + km × 1,5 €`, em que `km` é a distância em linha reta (Haversine) ao prestador elegível mais próximo. Sem prestador livre, a resposta tem só o preço base e o tempo é `null`.

**Tempo de chegada (Monte Carlo).** O servidor simula 5000 deslocações. Em cada uma, o tempo é:

*T = arranque + (d × circuidade / v) × 60 + atraso*

O arranque segue Uniforme(2, 8) min, a circuidade Uniforme(1,2; 1,5) e a velocidade Normal(30, 8) km/h truncada a \[10, 60\]; em 15 % dos casos há um atraso Exponencial com média de 8 min. A app mostra a mediana e o intervalo P10–P90, com mínimo de 5 min: a 5 km, por exemplo, dá 19 min (14 a 29). A semente vem da distância, por isso o resultado é repetível. Com o prestador a caminho, o tempo restante usa o mesmo modelo sem o arranque.

**Atribuição por ofertas.** O servidor propõe o pedido ao prestador disponível, com localização, sem pedido ativo e com especialidade igual à categoria, que esteja mais perto e ainda não o tenha recebido. O prestador tem 60 segundos para aceitar. Se recusar ou o prazo acabar, o pedido volta ao estado `criado` e é proposto ao seguinte. Um ciclo no servidor repete a procura a cada 5 s e cancela os pedidos sem prestador ao fim de 15 minutos (valores configuráveis no `.env`).

**QR Code.** Cada pedido tem um `codigo_qr` (UUID) que só o prestador recebe. O cliente lê-o no local, por isso a chegada não pode ser confirmada sem o prestador presente.

**Transições de estado.** Cada transição é atómica: um `UPDATE … WHERE id = ? AND estado IN (…)` só muda o estado se o atual for o esperado. Uma transição inválida devolve 409 Conflict.

**Segurança e privacidade.** Palavras-passe com bcrypt; token JWT `{ id, role, perfilId }` em todas as rotas exceto registo, login e categorias; controlo de papel (`cliente` / `tecnico`) e de dono do pedido. As fotografias só são vistas pelo cliente dono e pelo prestador atribuído, e o servidor verifica que o ficheiro é mesmo uma imagem.

### 7.4 Arquitetura da solução

A app nunca acede à base de dados: todos os pedidos passam pela API, que autentica, aplica as regras de negócio e só então lê ou escreve.

![Arquitetura da solução: app Flutter, API REST e base de dados MySQL](img/arquitetura.png)

*Figura 1 — Arquitetura da solução: app Flutter, API REST e base de dados MySQL*

### 7.5 Tecnologias utilizadas

**App:** Flutter 3 / Dart 3, com http, geolocator, geocoding, flutter_map (OpenStreetMap), mobile_scanner, qr_flutter, image_picker e flutter_secure_storage.

**Servidor:** Node.js, Express 5, mysql2, bcrypt, jsonwebtoken, multer e helmet; testes com `node:test`.

**Base de dados:** MySQL 8.

**Ferramentas:** VS Code, Android Studio, MySQL Workbench, Postman, Figma, GitHub e GitHub Projects.

### 7.6 Casos de utilização (versão atualizada)

Os passos de cada caso, com capturas de ecrã, estão no Manual do utilizador (secção 7.11).

| Caso de utilização                               | Fluxo principal                                                                                                                       | Alternativas e exceções                                                                   |
|------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------------|
| **UC1 (core) · Pedir reparação urgente** (cliente)   | Escolhe a categoria, descreve e junta fotos; o GPS preenche a morada; vê preço e chegada e confirma; acompanha no mapa; lê o QR à chegada | Sem prestador livre: nova procura a cada 5 s, cancelado ao fim de 15 min. QR errado: erro 400 |
| **UC2 · Executar um pedido** (prestador)             | Recebe a oferta (60 s); aceita ou recusa; mostra o QR no local; começa e conclui com o preço final                                        | Recusa ou prazo esgotado: passa ao seguinte. Transição fora de ordem: erro 409                |
| **UC3 · Cancelar e consultar o histórico** (cliente) | Cancela com confirmação; consulta o histórico e os pagamentos                                                                             | Pedido já em curso: erro 409                                                                  |
| **UC4 · Pagar e avaliar** (cliente)                  | Escolhe MB Way, cartão ou dinheiro; avalia de 1 a 5 estrelas                                                                              | Pagar ou avaliar duas vezes: erro 409                                                         |

### 7.7 Diagrama de classes (versão atualizada)

![Diagrama de classes (versão final)](img/diagrama_classes.png)

*Figura 2 — Diagrama de classes (versão final)*

Cliente e Tecnico especializam Utilizador. Um Cliente faz 0..\* pedidos; um Tecnico executa 0..\* pedidos e recebe 0..\* ofertas. Cada Pedido tem 1 categoria, 0..\* ofertas (uma por técnico), 0..\* fotos (ligação N:M), 0..1 pagamento e 0..1 avaliação. Face à 2.ª entrega, entraram Foto, Pagamento e PedidoOferta, e saiu Notificacao.

### 7.8 Dicionário de dados (modelo ER)

O modelo final tem **10 tabelas**. Cada coluna leva um prefixo de três letras da tabela de origem (`uti_`, `cli_`, `tec_`, `cts_`, `ped_`, `fot_`, `fop_`, `ava_`, `pag_`, `peo_`). O dicionário completo, coluna a coluna, está no BD Report final (`g04-bd_report(final).pdf`).

| Tabela        | Chaves e ligações                                  | Colunas principais                                                                                                                |
|-------------------|--------------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------|
| `utilizador`        | PK uti_id; email único                                 | nome, email, password_hash, telefone, latitude, longitude, tipo (cliente, tecnico, admin)                                             |
| `cliente`           | PK cli_id; FK → utilizador (1:1)                       | morada                                                                                                                                |
| `tecnico`           | PK tec_id; FK → utilizador (1:1)                       | especialidade, avaliacao_media, disponivel, localizacao_em                                                                            |
| `categoria_servico` | PK cts_id; nome único                                  | nome, icone_url, preco_base                                                                                                           |
| `pedido`            | PK ped_id; FK → cliente, tecnico (opcional), categoria | descricao, morada, latitude, longitude, estado (7 valores), preco_estimado, tempo_estimado_min, preco_final, `codigo_qr` (único), datas |
| `foto`              | PK fot_id; FK → utilizador                             | url, criado_em                                                                                                                        |
| `foto_pedido`       | PK fop_id; FK → foto, pedido                           | Liga fotografias a pedidos (N:M)                                                                                                      |
| `avaliacao`         | PK ava_id; FK → pedido (único), cliente, tecnico       | estrelas (CHECK 1–5), comentario, criado_em                                                                                           |
| `pagamento`         | PK pag_id; FK → pedido (único)                         | valor, metodo (MBWay, Cartao, Monetario), pagamento_em                                                                                |
| `pedido_oferta`     | PK peo_id; FK → pedido, tecnico; par único             | estado (pendente, aceite, recusada, expirada), criada_em, expira_em, respondida_em                                                    |

Face à 2.ª entrega entraram `foto`, `foto_pedido`, `pagamento` e `pedido_oferta`, e saiu `notificacao`. O `ped_tec_id` usa `ON DELETE SET NULL` para o pedido não se perder, e o par (pedido, técnico) único em `pedido_oferta` impede propor duas vezes o mesmo pedido ao mesmo técnico.

### 7.9 Guia de dados (BD exemplo)

**Dados de demonstração (fictícios).** Todas as datas são relativas a `NOW()`, por isso as consultas dão resultados coerentes em qualquer dia.

| Tabela         | Registos | O que representam                                                                    |
|--------------------|--------------|------------------------------------------------------------------------------------------|
| `categoria_servico`  | 6            | Eletricidade, Canalização, Pintura, Carpintaria, Limpeza, Serralharia                    |
| `utilizador`         | 17           | 5 clientes, 11 técnicos, 1 administrador                                                 |
| `cliente`            | 5            | Moradas em Lisboa, Porto e Coimbra                                                       |
| `tecnico`            | 11           | Inclui um indisponível e um sem localização, para testar a atribuição                    |
| `pedido`             | 23           | 13 concluídos, 1 em curso, 1 a caminho, 1 atribuído, 1 no local, 4 criados, 2 cancelados |
| `foto` / `foto_pedido` | 3 / 3        | Fotografias associadas aos pedidos 6 e 21                                                |
| `avaliacao`          | 11           | Só em pedidos concluídos                                                                 |
| `pagamento`          | 12           | Um por pedido concluído, exceto o pedido 7                                               |
| `pedido_oferta`      | 18           | 16 aceites, 1 pendente, 1 expirada                                                       |

**Consultas.** `queries.sql` tem 55 consultas e 2 vistas, em 9 grupos (básicas, agregações, subconsultas, atribuição por Haversine, vistas, integridade, operações, pagamentos, fotos e ofertas). As que alteram dados correm numa transação terminada em `ROLLBACK`. Em MariaDB 10.11 correm todas sem erros, e as 9 verificações de integridade devolvem 0 linhas.

### 7.10 Documentação REST

A documentação completa segue o formato *Documenting your API* (Bocoup) e cobre as 32 rotas, mais /health e `/health/db`, com parâmetros, respostas, erros e exemplos de chamada: [Documentos/API_REST.md](https://github.com/IADE-Informatica-Grupo04/ProntoFix/blob/main/Documentos/API_REST.md) (versão PDF em `Projeto_ProntoFix/04_Documentacao_Tecnica/ProntoFix API REST.pdf`).

### 7.11 Manual do utilizador

O manual (24 páginas, com capturas de ecrã) explica a utilização como cliente e como prestador, o perfil, as perguntas frequentes e as contas de demonstração: [ProntoFix_Manual_do_Utilizador.pdf](https://github.com/IADE-Informatica-Grupo04/ProntoFix/blob/main/Projeto_ProntoFix/04_Documentacao_Tecnica/ProntoFix_Manual_do_Utilizador.pdf).

## 8. Planeamento e calendarização final

O grupo trabalhou com Scrum: tarefas no GitHub Projects, a partir da WBS da proposta, e acompanhamento semanal. O repositório tem 29 *commits*, com mensagens no formato `tipo: descrição`. As três entregas cumpriram as datas do briefing: 02.10, 06.11 e 11.12.2026.

![Gantt final, setembro a dezembro de 2026](img/gantt_final.png)

*Figura 3 — Gantt final, setembro a dezembro de 2026*

As datas da base de dados, da API, da app e do Monte Carlo vêm dos *commits*; as fases de proposta e de usabilidade são aproximadas, a partir das datas de entrega.

### 8.1 Distribuição de tarefas

| Elemento    | Área principal                                   | Área de apoio                      |
|-----------------|------------------------------------------------------|----------------------------------------|
| Emanuel Jacinto | API REST e revisão                                   | Coordenação do grupo e GitHub Projects |
| Márcio Nhanga   | Base de dados MySQL                                  | Matemática Discreta                    |
| Narciso Correia | Interface e usabilidade (Figma, Style Guide, testes) | App Flutter, QR Code                   |
| Paulo Tibúrcio  | Aplicação Flutter                                    | Integração app-servidor                |

## 9. Autoavaliação face à proposta inicial

O ProntoFix cumpre o objetivo da proposta: um cliente com uma emergência doméstica pede ajuda em três passos, vê o preço e a chegada antes de confirmar, acompanha o prestador no mapa e confirma a chegada com um QR Code. Dos 24 requisitos funcionais da proposta v1, **19 foram feitos**, 2 ficaram parciais e 3 não foram feitos; todos os de prioridade alta foram feitos ou ficaram parciais.

### 9.1 Requisitos da proposta v1

Feitos (19): RF01–RF04, RF06–RF10, RF13, RF15–RF17 e RF19–RF24. Os restantes:

| ID | Requisito                          | Estado | Razão                                                                                    |
|--------|----------------------------------------|------------|----------------------------------------------------------------------------------------------|
| RF05   | Notificação quando um prestador aceita | Parcial    | Sem notificações *push*: o estado atualiza-se a cada 3 s. Prioridade dada ao fluxo principal |
| RF14   | Registo com categorias e validação     | Parcial    | A especialidade fica no registo; a verificação legal dos prestadores ficou fora do âmbito    |
| RF11   | Repetir um pedido anterior             | Não feito  | Prioridade baixa                                                                             |
| RF12   | Prestadores favoritos                  | Não feito  | Prioridade baixa                                                                             |
| RF18   | Rota até à morada do cliente           | Não feito  | O mapa mostra as posições, mas as distâncias são em linha reta, sem rotas reais              |

Nos não funcionais, o RNF04 ficou parcial (bcrypt feito, mas a API corre em HTTP) e o RNF02 (5 toques) é validado na Fase 2 de I&U.

### 9.2 Feito a mais

Perfil completo (dados, fotografia e palavra-passe); histórico de pagamentos e recebimentos; estatísticas do prestador com taxa de aceitação; tempo restante no mapa; cancelamento automático dos pedidos sem prestador ao fim de 15 min; 6 categorias em vez de 3; 49 testes automáticos e 55 consultas SQL.

### 9.3 O que foi alterado

- **Atribuição:** a proposta enviava o pedido a vários prestadores; a versão final propõe-o a um de cada vez, com prazo de 60 s, para evitar corridas.
- **Tempo de chegada:** o método ficou definido como Monte Carlo (Matemática Discreta).
- **Notificações:** o Firebase Cloud Messaging deu lugar à consulta periódica do estado, para dar prioridade ao fluxo principal.
- **Categorias:** passaram de 3 para 6, com preço base na BD (RNF11).

### 9.4 Testes e validação

O backend tem 49 testes automáticos (`node:test`): 11 unitários, sobre o Monte Carlo e o tempo restante, que passaram todos; e 38 de integração contra uma base de teste, sobre a atribuição, as fotografias e o fluxo completo por HTTP. Os testes de usabilidade (*walkthrough*, *think aloud* e gravação de ecrã) estão no relatório da Fase 2 de Interfaces e Usabilidade.

### 9.5 Limitações

O pagamento é simulado; sem notificações *push*, a app consulta o servidor a cada poucos segundos, o que gasta mais bateria e dados; as distâncias são em linha reta e o Monte Carlo não foi calibrado com tempos medidos; e o servidor corre localmente em HTTP, com as fotos no disco.

### 9.6 Trabalho futuro

Notificações *push* e pagamentos reais; rotas reais e Monte Carlo calibrado; verificação dos prestadores e painel de administração; servidor publicado com HTTPS e publicação nas lojas.

## 10. Bibliografia

- Universidade Europeia / IADE (2026). *Projeto Mobile — Project Briefing (L-EI)*, 2026-2027, 3.º semestre.
- Grupo 04 (2026). *ProntoFix*: proposta v1, relatório intermédio, BD Report final, documentação REST, manual do utilizador, memória descritiva e relatórios de Interfaces e Usabilidade. Pastas `Documentos/` e `Projeto_ProntoFix/` do repositório.
- Rocha, Andrade & Sampaio (2014). Heurísticas de usabilidade para aplicações móveis de ecrã tátil (HMT 1–11).
- Bocoup. *Documenting your API*. [bocoup.com/blog/documenting-your-api](https://bocoup.com/blog/documenting-your-api)
- Documentação oficial: [Flutter](https://docs.flutter.dev), [Node.js](https://nodejs.org/docs), [Express](https://expressjs.com), [MySQL 8.0](https://dev.mysql.com/doc/).
- Regulamento (UE) 2016/679 (RGPD). [eur-lex.europa.eu/eli/reg/2016/679/oj](https://eur-lex.europa.eu/eli/reg/2016/679/oj)
