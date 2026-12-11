# GRUPO 04 -  ProntoFix
### Ano Letivo: 2026/207 // 3º Semestre
### Licenciatura em Engenharia Informática

| Unidade Curricular| Docente |
|---|---|
|Programação de Dispositivos Móveis | João Monge |
|Redes e Comunicação de Dados | Pedro Rosa |
|Bases de Dados | Miguel Boavida |
|Interfaces e Usabilidade | Paula Neves |
|Matemática Discreta | Ricardo Manuel de Sousa |

## Resumo
O ProntoFix é uma aplicação móvel para pedir reparações urgentes ao domicílio, nas áreas de canalização, eletricidade e serralharia. Nasceu no Projeto Multidisciplinar do 3.º semestre da Licenciatura em Engenharia Informática da Universidade Europeia / IADE (Grupo 04), a partir de um problema concreto: numa emergência doméstica, como uma fuga de água, uma falha elétrica ou uma porta trancada, encontrar um profissional fiável, com preço claro e tempo de chegada previsível, é difícil e stressante. Hoje isso passa por pesquisas, chamadas sucessivas e orçamentos pouco transparentes.
As plataformas existentes em Portugal são, na maioria, generalistas, como a Oscar, ou funcionam por pedidos de orçamento, como a Zaask e a Habitissimo, o que não serve situações urgentes. O ProntoFix foca-se na rapidez, na transparência do preço e na visibilidade do tempo de chegada.
O fluxo principal é simples. O cliente escolhe a categoria, descreve o problema, tira uma foto e confirma a localização obtida por GPS. Antes de confirmar, vê uma estimativa de preço e de tempo de chegada; o tempo é calculado por um método de Monte Carlo, que simula muitas deslocações possíveis e devolve um valor central e um intervalo. O pedido é então proposto ao prestador disponível mais próximo e com a especialidade correspondente. O prestador tem um prazo para aceitar e, se recusar ou não responder, o pedido passa ao seguinte. Depois de aceite, o cliente acompanha o estado do serviço, e a chegada é validada por QR Code, mostrado pelo prestador e lido pelo cliente. No fim, o serviço fica registado com o preço final, o pagamento é simulado e o cliente avalia o prestador. O histórico dos pedidos fica sempre consultável.
Tecnicamente, o sistema tem três camadas: uma aplicação Flutter para clientes e prestadores, uma API REST em Node.js com arquitetura MVC e autenticação por token JWT, e uma base de dados relacional MySQL. As palavras-passe são guardadas com hash, a comunicação está prevista sobre HTTPS e o projeto usa apenas dados fictícios, em respeito pelo RGPD. A equipa trabalha com metodologia ágil, GitHub e GitHub Projects.
Além do produto, o projeto tem objetivos académicos: integrar as unidades curriculares do semestre (dispositivos móveis, bases de dados, interfaces e usabilidade, redes e matemática discreta) e aplicar os padrões MVC e REST. Ficam fora do âmbito os pagamentos reais, a publicação nas lojas e a verificação legal real dos profissionais.

## Contexto
### Problema abordado
Numa emergência doméstica (fuga de água, falha elétrica, porta trancada), encontrar um profissional fiável, com preço claro e tempo de chegada previsível, é difícil e stressante. Hoje passa por pesquisas, chamadas sucessivas e orçamentos pouco transparentes

### Motivação
As plataformas existentes são, na sua maioria, generalistas ou funcionam por pedido de 
orçamentos, o que não serve situações urgentes. Falta uma solução centrada na rapidez, na 
transparência do preço e na visibilidade do tempo de chegada.

### Objetivos
- **Objetivo geral**. Desenvolver uma app que ligue clientes com emergências domésticas ao prestador disponível mais próximo, de forma rápida, transparente e verificável.
- **Objetivos académicos**. Integrar as UCs do semestre; aplicar MVC e REST com MySQL; trabalhar em 
equipa com metodologia ágil, GitHub e GitHub Projects; cumprir o RGPD usando apenas dados fictícios. 
- **Objetivos específicos** 
    1. Permitir criar um pedido urgente em poucos toques (categoria, descrição, foto, localização 
    automática). 
    2. Atribuir o pedido ao prestador mais próximo e permitir o acompanhamento no mapa em tempo 
    real. 
    3. Mostrar estimativa de preço e de tempo de chegada antes da confirmação. 
    4. Validar a presença do prestador no local por QR Code. 
    5. Registar histórico, avaliações e prestadores favoritos. 
    6. Disponibilizar uma versão para prestadores (disponibilidade, pedidos, estado do serviço).

## Processo
### Metodologia utilizada
Para, e durante, o desenvolvimento da Prontofix a metodologia de escolha foi a metodologia Agile, Scrum.
A aplicação Flutter foi desenvolvida com base na arquitectura MVC e a API com base na arquiectura REST
### Ferramentas utilizadas
- Visual Studio Code
- Git/ GitHub Desktop/ GitHub / GitHub Projects
- Android Studio
- MySQL Workbench
- Postman / Thunder Client
- Figma
### Tecnologias utiizadas
- Flutter
- NodeJS
- MySQL
### A Nossa Equipa
|Aluno | Função Principal|
|-|-|
| Emanuel Jacinto | API e revisão|
| Márcio Nhanga   | Base de dados|
| Narciso Correia | Interface|
| Paulo Tibúrcio  | Aplicação Flutter|

## Resultados
### Descrição da solução desenvolvida
O ProntoFix é composto por três partes que comunicam entre si: uma **aplicação móvel** em Flutter (com uma vista para clientes e outra para prestadores), uma **API REST** em Node.js e uma **base de dados relacional** em MySQL
A aplicação não acede diretamente à base de dados. Todos os pedidos passam pela API, que identifica o utilizador (autenticação por token JWT, com as palavras-passe guardadas em hash), aplica as regras de negócio e só então lê ou escreve dados. O servidor segue a arquitetura MVC (rotas, controladores, serviços e modelos de acesso a dados) e a aplicação está organizada em ecrãs, serviços e modelos
A base de dados tem dez tabelas: utilizador, cliente, técnico, categoria de serviço, pedido, foto, foto do pedido, avaliação, pagamento e oferta de pedido. A tabela de ofertas regista a quem cada pedido foi proposto e até quando, o que permite passar o pedido ao prestador seguinte quando o primeiro recusa ou não responde
Cada pedido percorre os estados *criado → atribuído → a caminho → no local → em curso → concluído* (ou *cancelado*). As mudanças de estado são feitas pelo servidor, que só aceita transições válidas e só de quem tem permissão para as fazer. Todos os dados usados são fictícios, em respeito pelo RGPD

### Funcionalidades principais
| Funcionalidade | O que faz | Estado |
|---|---|---|
| Registo e sessão | O utilizador regista-se como cliente ou prestador e a sessão fica guardada de forma segura no telemóvel. | Implementada |
| Pedido urgente | O cliente escolhe a categoria, descreve o problema, tira uma foto e confirma a localização obtida por GPS (a morada pode ser corrigida). | Implementada |
| Estimativa | Antes de confirmar, o cliente vê o preço (base da categoria mais deslocação) e o tempo de chegada, calculado por Monte Carlo, com mediana e intervalo. | Implementada |
| Atribuição | O pedido é proposto ao prestador livre, da especialidade certa, mais próximo. O prestador tem um prazo para aceitar ou recusar; se recusar ou não responder, passa ao seguinte. | Implementada |
| Acompanhamento | O cliente vê o estado do serviço, os dados do prestador e a sua posição num mapa (OpenStreetMap), atualizados a cada poucos segundos. | Implementada |
| Chegada por QR Code | O prestador mostra um QR Code e o cliente lê-o com a câmara; o servidor valida o código antes de marcar a chegada. | Implementada |
| Serviço e avaliação | O prestador avança o estado do serviço e indica o valor final; o cliente avalia o prestador (1 a 5 estrelas e comentário) e consulta o histórico. | Implementada |
| Painel do prestador | O prestador ativa a disponibilidade, recebe as ofertas e vê os seus pedidos ativos. | Implementada |
| Pagamento | O cliente escolhe o método e conclui o pagamento, sem qualquer cobrança real. | Simulada |

Para demonstrações com um só telemóvel, a aplicação pode ainda simular o deslocamento do prestador em vez de usar o GPS real.

### Contributos relevantes
- **Atribuição robusta.** O pedido é proposto a um prestador de cada vez, com prazo de resposta e reatribuição. As operações são transações com bloqueio, que impedem propor dois pedidos ao mesmo prestador em simultâneo e aceitar uma oferta fora de prazo.
- **Estimativa com intervalo.** Em vez de um valor único, o tempo de chegada vem de uma simulação de Monte Carlo (mediana e intervalo), ligando o método numérico da Matemática Discreta a uma funcionalidade visível ao utilizador.
- **Chegada verificável.** O código do QR só é visível para o prestador atribuído, e só o cliente do pedido o pode validar, com o prestador a caminho. Isto evita confirmações falsas.
- **Fotos com privacidade.** O servidor valida o tipo de ficheiro pelo conteúdo, guarda-o com um nome aleatório e só o entrega ao cliente do pedido e ao prestador atribuído.
- **Integração das unidades curriculares.** Cada unidade deixa um resultado visível no produto: Flutter e Node.js, base de dados MySQL, Figma e avaliação de usabilidade, documentação REST e Monte Carlo.
- **Qualidade verificável.** Testes automáticos cobrem a atribuição de pedidos, o envio de fotos e a estimativa, e a documentação inclui a API REST e o dicionário de dados.
- **Base extensível.** Novas categorias de serviço entram como dados na base de dados, sem alterar o código.

## Reflexão
### Lições aprendidas
- **Combinar o contrato da API cedo e Pôr as regras no servidor.** Definir os endpoints e o formato do JSON antes de implementar permite que a aplicação e o servidor evoluam em paralelo. Quando os dois lados partiram de contratos diferentes, a solução foi adaptar a aplicação à API e à sua documentação REST, o que resolveu as divergências. As transições de estado, as permissões e a validação das fotos e do código QR estão no servidor e não na aplicação. A aplicação limita-se a mostrar e a pedir, e as regras não dependem de quem usa o telemóvel
- **Rever a base de dados** O modelo passou de sete para dez tabelas ao longo do semestre (fotos, pagamento e ofertas de pedido). Os scripts `create.sql` e `populate.sql`, versionados no repositório do Github, permitiram refazer a base de dados sempre que o modelo mudava

### Limitações
- **Pagamento simulado** O pagamento não cobra nada apesar de já passar pela API
- **Sem notificações push** A aplicação consulta o servidor a cada poucos segundos para saber o estado do pedido, o que gasta mais bateria e dados do que uma notificação.
- **Estimativas simplificadas** As distâncias são em linha reta, sem rotas reais, e o modelo de Monte Carlo não foi calibrado com tempos medidos. Nas demonstrações, o deslocamento do prestador é simulado por omissão.
- **Ambiente local** O servidor corre em ambiente local e as fotos ficam no disco do servidor 

### Trabalho futuro
- **Pagamentos reais, notificações push e chat real.** As notificações com Firebase Cloud Messaging estavam previstas na proposta inicial.
- **Mais flexibilidade no modelo.** ex: Prestadores com várias categorias 
- **Estimativas melhores.** calibrar o Monte Carlo com dados reais, e usar rotas reais em vez de linhas retas.
- **Confiança e administração.** Verificação dos prestadores e um painel de administração.
- **Preparar a escala.** Fotos em armazenamento na nuvem, servidor publicado com HTTPS e publicação da aplicação nas lojas.
