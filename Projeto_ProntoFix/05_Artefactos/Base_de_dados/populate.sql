-- ============================================================
--  ProntoFix — populate.sql
--  Grupo 04 · Dispositivos Móveis · IADE / Universidade Europeia
-- ============================================================
--  Resumo dos dados:
--    17 utilizadores : 5 clientes, 11 técnicos, 1 admin
--    11 técnicos     : 6 cobrem Eletricidade/Canalização (casos de atribuição),
--                      os restantes cobrem Pintura, Limpeza, Serralharia, Carpintaria
--    23 pedidos      : 11 concluídos, 1 em curso, 1 a caminho, 1 atribuído,
--                      1 no local, 4 criados (à espera), 2 cancelados
--    11 avaliações   : 1 a 5 estrelas, todas em pedidos concluídos
--    12 pagamentos   : todos os pedidos concluídos, menos o 7 (fica "por pagar")
--    18 ofertas      : 1 por técnico atribuído (aceite, pendente ou expirada)
--     3 fotos        : pedido 6 (2 fotos) e pedido 21 (1 foto)
-- ============================================================

USE prontofix;

SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;

-- ─────────────────────────────────────────────
--  0. LIMPEZA (torna o script repetível e os IDs previsíveis)
--     Comenta este bloco se NÃO quiseres apagar dados existentes.
-- ─────────────────────────────────────────────
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE pedido_oferta;
TRUNCATE TABLE pagamento;
TRUNCATE TABLE avaliacao;
TRUNCATE TABLE foto_pedido;
TRUNCATE TABLE pedido;
TRUNCATE TABLE tecnico;
TRUNCATE TABLE cliente;
TRUNCATE TABLE utilizador;
TRUNCATE TABLE foto;
TRUNCATE TABLE categoria_servico;
SET FOREIGN_KEY_CHECKS = 1;

-- ─────────────────────────────────────────────
--  1. CATEGORIAS DE SERVIÇO
--     preco_base = base da estimativa de preço
--     IDs: 1 Eletricidade · 2 Canalização · 3 Pintura
--          4 Carpintaria · 5 Limpeza · 6 Serralharia
-- ─────────────────────────────────────────────
INSERT INTO categoria_servico (cts_nome, cts_icone_url, cts_preco_base) VALUES
    ('Eletricidade',  NULL, 50.00),
    ('Canalização',   NULL, 45.00),
    ('Pintura',       NULL, 55.00),
    ('Carpintaria',   NULL, 55.00),
    ('Limpeza',       NULL, 35.00),
    ('Serralharia',   NULL, 60.00);

-- ─────────────────────────────────────────────
--  2. UTILIZADORES  (palavra-passe de todos: Teste123, bcrypt)
--     IDs 1-6 mantêm-se iguais à versão anterior.
--       1 João (cliente) · 2 Ana (cliente) · 3 Carlos · 4 Sergio · 5 António
--       6 Admin · 7 Marta (cliente) · 8 Ricardo (cliente) · 9 Beatriz (cliente)
--       10-17 técnicos novos
--     Clientes: localização base. Técnicos: a posição atual é definida mais abaixo (UPDATE).
-- ─────────────────────────────────────────────
INSERT INTO utilizador
(uti_nome, uti_email, uti_password_hash, uti_telefone, uti_latitude, uti_longitude, uti_tipo)
VALUES
('João Silva',        'joao@email.com',      '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '912345678', 38.7223, -9.1393, 'cliente'),  -- 1
('Ana Costa',         'ana@email.com',       '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '923456789', 41.1579, -8.6291, 'cliente'),  -- 2
('Carlos Mendes',     'carlos@email.com',    '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '954567890', NULL,    NULL,    'tecnico'),  -- 3
('Sergio Mendes',     'sergio@email.com',    '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '964567890', NULL,    NULL,    'tecnico'),  -- 4
('António Gonçalves', 'antonio@email.com',   '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '974567890', NULL,    NULL,    'tecnico'),  -- 5
('Admin ProntoFix',   'admin@prontofix.com', '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '900000000', NULL,    NULL,    'admin'),    -- 6
('Marta Ferreira',    'marta@email.com',     '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '931234567', 38.7369, -9.1427, 'cliente'),  -- 7
('Ricardo Oliveira',  'ricardo@email.com',   '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '932345678', 41.1469, -8.6051, 'cliente'),  -- 8
('Beatriz Almeida',   'beatriz@email.com',   '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '933456789', 40.2115, -8.4292, 'cliente'),  -- 9
('Miguel Rocha',      'miguel@email.com',    '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965111111', NULL,    NULL,    'tecnico'),  -- 10
('Tiago Lopes',       'tiago@email.com',     '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965222222', NULL,    NULL,    'tecnico'),  -- 11
('Rui Pereira',       'rui@email.com',       '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965333333', NULL,    NULL,    'tecnico'),  -- 12
('Helena Matos',      'helena@email.com',    '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965444444', NULL,    NULL,    'tecnico'),  -- 13
('Fábio Dias',        'fabio@email.com',     '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965555555', NULL,    NULL,    'tecnico'),  -- 14
('Sofia Ramos',       'sofia@email.com',     '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965666666', NULL,    NULL,    'tecnico'),  -- 15
('Nuno Teixeira',     'nuno@email.com',      '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965777777', NULL,    NULL,    'tecnico'),  -- 16
('Paulo Carvalho',    'paulo@email.com',     '$2b$10$ok/exshmY2/XZ40oE5xI4e9sh/nbxgpxZoLJ3VUGmV27HjwcL4ddO', '965888888', NULL,    NULL,    'tecnico');  -- 17

-- ─────────────────────────────────────────────
--  3. CLIENTES   (cliente.id: 1 João · 2 Ana · 3 Marta · 4 Ricardo · 5 Beatriz)
--     Beatriz nunca faz pedidos → testa Q17 (NOT EXISTS).
-- ─────────────────────────────────────────────
INSERT INTO cliente (cli_uti_id, cli_morada) VALUES
(1, 'Rua das Flores, Lisboa'),
(2, 'Avenida Central, Porto'),
(7, 'Avenida da República, Lisboa'),
(8, 'Rua de Santa Catarina, Porto'),
(9, 'Rua Ferreira Borges, Coimbra');

-- ─────────────────────────────────────────────
--  4. TÉCNICOS
--     A especialidade tem de ser igual ao nome da categoria (é assim que a API
--     atribui pedidos). A posição atual do prestador está em utilizador (ver abaixo).
--     tec_avaliacao_media coincide com a média real das avaliações (ver secção 6),
--     para a verificação Q33 devolver 0 linhas.
--
--     id  nome      especialidade  cidade    disponível  casos de teste
--     1   Carlos    Eletricidade   Lisboa    sim         ocupado (pedido 16) e com serviço concluído hoje
--     2   Sergio    Canalização    Porto     sim         ocupado (pedido 2, em curso)
--     3   António   Canalização    Lisboa    sim         livre, avaliações más (média 2.00)
--     4   Miguel    Eletricidade   Lisboa    sim         livre, o mais próximo de @lat/@lng
--     5   Tiago     Eletricidade   Cascais   sim         livre, mais longe (~23 km)
--     6   Rui       Eletricidade   Lisboa    NÃO         muito perto, mas indisponível
--     7   Helena    Eletricidade   —         sim         sem localização (excluída da atribuição)
--     8   Fábio     Pintura        Lisboa    sim         ocupado (pedido 17), só 1 avaliação
--     9   Sofia     Limpeza        Porto     sim         livre, 2 avaliações boas
--     10  Nuno      Serralharia    Lisboa    sim         ocupado (pedido 18)
--     11  Paulo     Carpintaria    Porto     sim         nunca trabalhou (sem avaliação)
-- ─────────────────────────────────────────────
INSERT INTO tecnico
(tec_uti_id, tec_especialidade, tec_avaliacao_media, tec_disponivel, tec_localizacao_em)
VALUES
( 3, 'Eletricidade', 4.50, 1, NOW() - INTERVAL 2 MINUTE),
( 4, 'Canalização',  5.00, 1, NOW() - INTERVAL 5 MINUTE),
( 5, 'Canalização',  2.00, 1, NOW() - INTERVAL 1 MINUTE),
(10, 'Eletricidade', 4.50, 1, NOW() - INTERVAL 3 MINUTE),
(11, 'Eletricidade', NULL, 1, NOW() - INTERVAL 8 MINUTE),
(12, 'Eletricidade', NULL, 0, NOW() - INTERVAL 3 HOUR),
(13, 'Eletricidade', NULL, 1, NULL),
(14, 'Pintura',      4.00, 1, NOW() - INTERVAL 4 MINUTE),
(15, 'Limpeza',      4.50, 1, NOW() - INTERVAL 6 MINUTE),
(16, 'Serralharia',  NULL, 1, NOW() - INTERVAL 2 MINUTE),
(17, 'Carpintaria',  NULL, 1, NOW() - INTERVAL 10 MINUTE);

-- A posição atual de cada técnico vive em utilizador (uti_latitude / uti_longitude);
-- tec_localizacao_em diz quando foi atualizada. Helena (13) não tem localização.
UPDATE utilizador SET uti_latitude = 38.7300, uti_longitude = -9.1400 WHERE uti_id = 3;
UPDATE utilizador SET uti_latitude = 41.1496, uti_longitude = -8.6109 WHERE uti_id = 4;
UPDATE utilizador SET uti_latitude = 38.7580, uti_longitude = -9.1530 WHERE uti_id = 5;
UPDATE utilizador SET uti_latitude = 38.7480, uti_longitude = -9.1550 WHERE uti_id = 10;
UPDATE utilizador SET uti_latitude = 38.6979, uti_longitude = -9.4215 WHERE uti_id = 11;
UPDATE utilizador SET uti_latitude = 38.7350, uti_longitude = -9.1450 WHERE uti_id = 12;
UPDATE utilizador SET uti_latitude = 38.7100, uti_longitude = -9.1300 WHERE uti_id = 14;
UPDATE utilizador SET uti_latitude = 41.1650, uti_longitude = -8.6300 WHERE uti_id = 15;
UPDATE utilizador SET uti_latitude = 38.7800, uti_longitude = -9.1100 WHERE uti_id = 16;
UPDATE utilizador SET uti_latitude = 41.1400, uti_longitude = -8.6000 WHERE uti_id = 17;

-- ─────────────────────────────────────────────
--  5. PEDIDOS
--     Estados: criado | atribuido | a_caminho | no_local | em_curso | concluido | cancelado
--     preco_final e concluido_em só existem em pedidos concluídos.
--     Cada técnico tem no máximo 1 serviço ativo (Q32 devolve 0 linhas).
--
--     id  cliente  técnico  categoria     estado      nota
--     1   João     Carlos   Eletricidade  concluido   (original)
--     2   Ana      Sergio   Canalização   em_curso    (original)
--     3   João     —        Pintura       criado      (original; é o MIN(id) "criado" usado no Q34)
--     4   Marta    Carlos   Eletricidade  concluido   acima da média da categoria
--     5   João     Miguel   Eletricidade  concluido
--     6   Marta    Miguel   Eletricidade  concluido   o mais caro da categoria (+40 € vs estimativa)
--     7   João     Carlos   Eletricidade  concluido   HOJE, sem avaliação (Q16, Q19)
--     8   Ana      Sergio   Canalização   concluido   acima da média da categoria
--     9   Ricardo  Sergio   Canalização   concluido
--    10   Marta    António  Canalização   concluido   preço final < estimativa
--    11   Marta    António  Canalização   concluido
--    12   Marta    Fábio    Pintura       concluido
--    13   Ana      Sofia    Limpeza       concluido
--    14   Ana      Sofia    Limpeza       concluido
--    15   Marta    Nuno     Serralharia   concluido   sem avaliação (Q19)
--    16   João     Carlos   Eletricidade  a_caminho
--    17   Marta    Fábio    Pintura       atribuido
--    18   João     Nuno     Serralharia   no_local
--    19   Marta    —        Eletricidade  criado      à espera há 4 min
--    20   Ana      —        Limpeza       criado      à espera há 35 min
--    21   Ricardo  —        Canalização   criado      à espera há 2 h
--    22   João     —        Carpintaria   cancelado   antes de ser atribuído
--    23   João     Miguel   Eletricidade  cancelado   depois de atribuído
-- ─────────────────────────────────────────────
-- Conclusão do pedido 7: "há ~3 h", mas nunca antes das 00:01 de hoje nem no futuro,
-- para o Q16 (serviços/ganhos de hoje) funcionar a qualquer hora do dia.
SET @p7_fim = LEAST(NOW(), GREATEST(NOW() - INTERVAL 3 HOUR, TIMESTAMP(CURDATE()) + INTERVAL 1 MINUTE));

INSERT INTO pedido
(ped_cli_id, ped_tec_id, ped_cts_id, ped_descricao, ped_morada, ped_latitude, ped_longitude,
 ped_estado, ped_preco_estimado, ped_tempo_estimado_min, ped_preco_final, ped_codigo_qr, ped_criado_em, ped_concluido_em)
VALUES
-- 1
(1, 1, 1, 'Tomada da sala deixou de funcionar e precisa de reparação',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'concluido', 45.00, 15, 50.00, 'a0000000-0000-4000-8000-000000000001',
    NOW() - INTERVAL 2 DAY, NOW() - INTERVAL 2 DAY + INTERVAL 60 MINUTE),
-- 2
(2, 2, 2, 'Fuga de água debaixo do lava-loiça',
    'Avenida Central, Porto', 41.1579, -8.6291,
    'em_curso', 80.00, 20, NULL, 'a0000000-0000-4000-8000-000000000002',
    NOW() - INTERVAL 90 MINUTE, NULL),
-- 3
(1, NULL, 3, 'Pintura de uma parede do quarto',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'criado', 60.00, NULL, NULL, 'a0000000-0000-4000-8000-000000000003',
    NOW() - INTERVAL 10 MINUTE, NULL),
-- 4
(3, 1, 1, 'Quadro elétrico dispara sempre que se liga o forno',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'concluido', 60.00, 18, 85.00, 'a0000000-0000-4000-8000-000000000004',
    NOW() - INTERVAL 5 DAY, NOW() - INTERVAL 5 DAY + INTERVAL 90 MINUTE),
-- 5
(1, 4, 1, 'Instalação de dois pontos de luz na cozinha',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'concluido', 50.00, 12, 55.00, 'a0000000-0000-4000-8000-000000000005',
    NOW() - INTERVAL 9 DAY, NOW() - INTERVAL 9 DAY + INTERVAL 45 MINUTE),
-- 6
(3, 4, 1, 'Substituição da cablagem antiga do corredor',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'concluido', 70.00, 15, 110.00, 'a0000000-0000-4000-8000-000000000006',
    NOW() - INTERVAL 12 DAY, NOW() - INTERVAL 12 DAY + INTERVAL 120 MINUTE),
-- 7  (concluído hoje)
(1, 1, 1, 'Interruptor da casa de banho a fazer faíscas',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'concluido', 40.00, 10, 45.00, 'a0000000-0000-4000-8000-000000000007',
    @p7_fim - INTERVAL 60 MINUTE, @p7_fim),
-- 8
(2, 2, 2, 'Esquentador sem água quente',
    'Avenida Central, Porto', 41.1579, -8.6291,
    'concluido', 80.00, 20, 95.00, 'a0000000-0000-4000-8000-000000000008',
    NOW() - INTERVAL 3 DAY, NOW() - INTERVAL 3 DAY + INTERVAL 75 MINUTE),
-- 9
(4, 2, 2, 'Torneira da cozinha a pingar',
    'Rua de Santa Catarina, Porto', 41.1469, -8.6051,
    'concluido', 50.00, 15, 60.00, 'a0000000-0000-4000-8000-000000000009',
    NOW() - INTERVAL 7 DAY, NOW() - INTERVAL 7 DAY + INTERVAL 50 MINUTE),
-- 10
(3, 3, 2, 'Desentupimento de sanita',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'concluido', 70.00, 15, 65.00, 'a0000000-0000-4000-8000-000000000010',
    NOW() - INTERVAL 4 DAY, NOW() - INTERVAL 4 DAY + INTERVAL 80 MINUTE),
-- 11
(3, 3, 2, 'Substituição do sifão do lavatório',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'concluido', 55.00, 15, 55.00, 'a0000000-0000-4000-8000-000000000011',
    NOW() - INTERVAL 11 DAY, NOW() - INTERVAL 11 DAY + INTERVAL 40 MINUTE),
-- 12
(3, 8, 3, 'Pintura da sala e do corredor',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'concluido', 120.00, 25, 140.00, 'a0000000-0000-4000-8000-000000000012',
    NOW() - INTERVAL 6 DAY, NOW() - INTERVAL 6 DAY + INTERVAL 300 MINUTE),
-- 13
(2, 9, 5, 'Limpeza geral de apartamento T2',
    'Avenida Central, Porto', 41.1579, -8.6291,
    'concluido', 35.00, 20, 35.00, 'a0000000-0000-4000-8000-000000000013',
    NOW() - INTERVAL 8 DAY, NOW() - INTERVAL 8 DAY + INTERVAL 180 MINUTE),
-- 14
(2, 9, 5, 'Limpeza pós-obra da cozinha',
    'Avenida Central, Porto', 41.1579, -8.6291,
    'concluido', 40.00, 20, 38.00, 'a0000000-0000-4000-8000-000000000014',
    NOW() - INTERVAL 1 DAY, NOW() - INTERVAL 1 DAY + INTERVAL 150 MINUTE),
-- 15
(3, 10, 6, 'Substituição da fechadura da porta de entrada',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'concluido', 90.00, 25, 100.00, 'a0000000-0000-4000-8000-000000000015',
    NOW() - INTERVAL 10 DAY, NOW() - INTERVAL 10 DAY + INTERVAL 70 MINUTE),
-- 16
(1, 1, 1, 'Candeeiro da sala sem luz, suspeita de curto-circuito',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'a_caminho', 55.00, 12, NULL, 'a0000000-0000-4000-8000-000000000016',
    NOW() - INTERVAL 25 MINUTE, NULL),
-- 17
(3, 8, 3, 'Pintar o teto da casa de banho (humidade)',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'atribuido', 65.00, 22, NULL, 'a0000000-0000-4000-8000-000000000017',
    NOW() - INTERVAL 15 MINUTE, NULL),
-- 18
(1, 10, 6, 'Porta da varanda encravada, precisa de ajuste',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'no_local', 70.00, 18, NULL, 'a0000000-0000-4000-8000-000000000018',
    NOW() - INTERVAL 70 MINUTE, NULL),
-- 19
(3, NULL, 1, 'Tomadas da sala sem corrente',
    'Avenida da República, Lisboa', 38.7369, -9.1427,
    'criado', 55.00, NULL, NULL, 'a0000000-0000-4000-8000-000000000019',
    NOW() - INTERVAL 4 MINUTE, NULL),
-- 20
(2, NULL, 5, 'Limpeza de escritório',
    'Avenida Central, Porto', 41.1579, -8.6291,
    'criado', 35.00, NULL, NULL, 'a0000000-0000-4000-8000-000000000020',
    NOW() - INTERVAL 35 MINUTE, NULL),
-- 21
(4, NULL, 2, 'Cano partido na casa de banho',
    'Rua de Santa Catarina, Porto', 41.1469, -8.6051,
    'criado', 60.00, NULL, NULL, 'a0000000-0000-4000-8000-000000000021',
    NOW() - INTERVAL 2 HOUR, NULL),
-- 22
(1, NULL, 4, 'Montagem de roupeiro embutido',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'cancelado', 70.00, NULL, NULL, 'a0000000-0000-4000-8000-000000000022',
    NOW() - INTERVAL 6 DAY, NULL),
-- 23
(1, 4, 1, 'Instalação de ventoinha no teto',
    'Rua das Flores, Lisboa', 38.7223, -9.1393,
    'cancelado', 50.00, 14, NULL, 'a0000000-0000-4000-8000-000000000023',
    NOW() - INTERVAL 3 DAY, NULL);

-- ─────────────────────────────────────────────
--  6. AVALIAÇÕES  (só em pedidos concluídos; no máximo 1 por pedido)
--     Distribuição: 5★ ×5 · 4★ ×4 · 3★ ×1 · 1★ ×1
--     Média por técnico (bate com tecnico.tec_avaliacao_media):
--       Carlos 4.50 (2) · Sergio 5.00 (2) · António 2.00 (2) · Miguel 4.50 (2)
--       Fábio 4.00 (1)  · Sofia 4.50 (2)
--     Pedidos concluídos SEM avaliação: 7 e 15
-- ─────────────────────────────────────────────
INSERT INTO avaliacao
(ava_ped_id, ava_cli_id, ava_tec_id, ava_estrelas, ava_comentario, ava_criado_em)
VALUES
( 1, 1, 1, 5, 'Excelente serviço, técnico muito profissional e resolveu o problema rapidamente.', NOW() - INTERVAL 2 DAY + INTERVAL 2 HOUR),
( 4, 3, 1, 4, 'Bom trabalho, apenas demorou um pouco mais do que o previsto.',                    NOW() - INTERVAL 5 DAY + INTERVAL 3 HOUR),
( 5, 1, 4, 5, 'Rápido, simpático e deixou tudo limpo.',                                          NOW() - INTERVAL 9 DAY + INTERVAL 2 HOUR),
( 6, 3, 4, 4, 'Trabalho bem feito, mas o preço final ficou acima da estimativa.',                NOW() - INTERVAL 12 DAY + INTERVAL 4 HOUR),
( 8, 2, 2, 5, 'Voltei a ter água quente no mesmo dia. Recomendo.',                               NOW() - INTERVAL 3 DAY + INTERVAL 2 HOUR),
( 9, 4, 2, 5, NULL,                                                                              NOW() - INTERVAL 7 DAY + INTERVAL 1 HOUR),
(10, 3, 3, 1, 'Chegou muito atrasado e o problema voltou a aparecer.',                           NOW() - INTERVAL 4 DAY + INTERVAL 3 HOUR),
(11, 3, 3, 3, 'Resolveu, mas sem grande cuidado com a limpeza do local.',                        NOW() - INTERVAL 11 DAY + INTERVAL 2 HOUR),
(12, 3, 8, 4, 'Boa pintura. Faltou apenas um retoque num canto.',                                NOW() - INTERVAL 6 DAY + INTERVAL 6 HOUR),
(13, 2, 9, 5, 'A casa ficou impecável.',                                                         NOW() - INTERVAL 8 DAY + INTERVAL 4 HOUR),
(14, 2, 9, 4, 'Muito bom, ainda ficaram alguns vestígios de pó.',                                NOW() - INTERVAL 1 DAY + INTERVAL 3 HOUR);

-- ─────────────────────────────────────────────
--  7. FOTOS DOS PEDIDOS  (foto + foto_pedido)
--     fot_url = nome do ficheiro em backend/uploads/pedidos/ (o servidor só serve
--     ficheiros com nome UUID). fot_uti_id = quem a enviou.
--     Pedido 6 tem 2 fotos (da Marta), pedido 21 tem 1 (do Ricardo).
-- ─────────────────────────────────────────────
INSERT INTO foto (fot_url, fot_uti_id, fot_criado_em) VALUES
('5e0f6a3c-1b2d-4c8e-9a41-0d7c2b9e6f01.jpg', 7, NOW() - INTERVAL 12 DAY),   -- 1  Marta
('5e0f6a3c-1b2d-4c8e-9a41-0d7c2b9e6f02.jpg', 7, NOW() - INTERVAL 12 DAY),   -- 2  Marta
('5e0f6a3c-1b2d-4c8e-9a41-0d7c2b9e6f03.jpg', 8, NOW() - INTERVAL 2 HOUR);   -- 3  Ricardo

INSERT INTO foto_pedido (fop_fot_id, fop_ped_id) VALUES
(1, 6),
(2, 6),
(3, 21);

-- ─────────────────────────────────────────────
--  8. PAGAMENTOS  (1 por pedido; pag_valor = preço final; método: MBWay | Cartao | Monetario)
--     Todos os concluídos estão pagos, exceto o pedido 7 (concluído hoje, "por pagar").
-- ─────────────────────────────────────────────
INSERT INTO pagamento (pag_ped_id, pag_valor, pag_metodo, pag_pagamento_em)
SELECT ped_id,
       ped_preco_final,
       ELT(1 + MOD(ped_id, 3), 'MBWay', 'Cartao', 'Monetario'),
       ped_concluido_em + INTERVAL 10 MINUTE
  FROM pedido
 WHERE ped_estado = 'concluido' AND ped_id <> 7;

-- ─────────────────────────────────────────────
--  9. OFERTAS A TÉCNICOS  (histórico de quem recebeu cada pedido)
--     aceite   → pedidos em curso ou concluídos
--     pendente → pedido 17 (Fábio ainda pode aceitar, prazo daqui a 10 min)
--     expirada → pedido 23 (cancelado depois de atribuído)
-- ─────────────────────────────────────────────
INSERT INTO pedido_oferta (peo_ped_id, peo_tec_id, peo_estado, peo_criada_em, peo_expira_em, peo_respondida_em)
SELECT ped_id, ped_tec_id, 'aceite', ped_criado_em, ped_criado_em + INTERVAL 60 SECOND, ped_criado_em + INTERVAL 30 SECOND
  FROM pedido
 WHERE ped_tec_id IS NOT NULL AND ped_estado IN ('a_caminho', 'no_local', 'em_curso', 'concluido');

INSERT INTO pedido_oferta (peo_ped_id, peo_tec_id, peo_estado, peo_criada_em, peo_expira_em, peo_respondida_em)
SELECT ped_id, ped_tec_id, 'pendente', NOW(), NOW() + INTERVAL 10 MINUTE, NULL
  FROM pedido WHERE ped_id = 17;

INSERT INTO pedido_oferta (peo_ped_id, peo_tec_id, peo_estado, peo_criada_em, peo_expira_em, peo_respondida_em)
SELECT ped_id, ped_tec_id, 'expirada', ped_criado_em, ped_criado_em + INTERVAL 60 SECOND, ped_criado_em + INTERVAL 60 SECOND
  FROM pedido WHERE ped_id = 23;
