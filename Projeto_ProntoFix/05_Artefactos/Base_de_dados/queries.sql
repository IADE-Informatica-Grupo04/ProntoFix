-- ============================================================
--  ProntoFix — queries.sql
--  Grupo 04 · Dispositivos Móveis · IADE / Universidade Europeia
-- ============================================================
USE prontofix;
-- ============================================================
--  A. CONSULTAS BÁSICAS (SELECT, JOIN, filtros)
-- ============================================================

-- Q01 · Utilizadores por tipo
SELECT uti_tipo AS tipo, COUNT(*) AS total
  FROM utilizador
 GROUP BY uti_tipo
 ORDER BY total DESC;

-- Q02 · Prestadores disponíveis, com especialidade, avaliação e localização atual
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome, t.tec_especialidade AS especialidade,
       t.tec_avaliacao_media AS avaliacao_media,
       u.uti_latitude AS latitude, u.uti_longitude AS longitude,
       t.tec_localizacao_em AS localizacao_em
  FROM tecnico t
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
 WHERE t.tec_disponivel = 1
 ORDER BY t.tec_avaliacao_media DESC, u.uti_nome;

-- Q03 · Visão geral de todos os pedidos (cliente, categoria, prestador)
--       LEFT JOIN no prestador: um pedido "criado" ainda não tem técnico.
SELECT p.ped_id AS id, p.ped_estado AS estado, c.cts_nome AS categoria,
       cu.uti_nome AS cliente,
       tu.uti_nome AS prestador,
       p.ped_preco_estimado AS preco_estimado, p.ped_preco_final AS preco_final,
       p.ped_criado_em AS criado_em
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  JOIN cliente cl          ON cl.cli_id = p.ped_cli_id
  JOIN utilizador cu       ON cu.uti_id = cl.cli_uti_id
  LEFT JOIN tecnico t      ON t.tec_id = p.ped_tec_id
  LEFT JOIN utilizador tu  ON tu.uti_id = t.tec_uti_id
 ORDER BY p.ped_criado_em DESC;

-- Q04 · Histórico de um cliente (os mais recentes primeiro), com o estado do pagamento
SELECT p.ped_id AS id, p.ped_estado AS estado, c.cts_nome AS categoria, p.ped_descricao AS descricao,
       tu.uti_nome AS prestador, p.ped_preco_final AS preco_final,
       pg.pag_metodo AS metodo_pagamento, p.ped_criado_em AS criado_em
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  LEFT JOIN tecnico t      ON t.tec_id = p.ped_tec_id
  LEFT JOIN utilizador tu  ON tu.uti_id = t.tec_uti_id
  LEFT JOIN pagamento pg   ON pg.pag_ped_id = p.ped_id
 WHERE p.ped_cli_id = @cliente_id
 ORDER BY p.ped_criado_em DESC;

-- Q05 · Pedidos ativos de um prestador (os que a app mostra no ecrã de trabalho)
SELECT p.ped_id AS id, p.ped_estado AS estado, c.cts_nome AS categoria, p.ped_morada AS morada,
       cu.uti_nome AS cliente, cu.uti_telefone AS telefone
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  JOIN cliente cl          ON cl.cli_id = p.ped_cli_id
  JOIN utilizador cu       ON cu.uti_id = cl.cli_uti_id
 WHERE p.ped_tec_id = @tecnico_id
   AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso')
 ORDER BY p.ped_criado_em;

-- Q06 · Pedidos à espera de prestador (estado "criado", sem técnico)
SELECT p.ped_id AS id, c.cts_nome AS categoria, p.ped_morada AS morada, p.ped_criado_em AS criado_em,
       TIMESTAMPDIFF(MINUTE, p.ped_criado_em, NOW()) AS minutos_em_espera
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
 WHERE p.ped_estado = 'criado' AND p.ped_tec_id IS NULL
 ORDER BY p.ped_criado_em;

-- Q07 · Ofertas pendentes de um prestador ainda dentro do prazo
--       (substitui as notificações: é o "novo pedido" que a app mostra ao técnico)
SELECT o.peo_id AS oferta_id, p.ped_id AS pedido_id, c.cts_nome AS categoria,
       p.ped_descricao AS descricao, p.ped_morada AS morada, p.ped_preco_estimado AS preco_estimado,
       TIMESTAMPDIFF(SECOND, NOW(), o.peo_expira_em) AS segundos_para_responder
  FROM pedido_oferta o
  JOIN pedido p            ON p.ped_id = o.peo_ped_id
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
 WHERE o.peo_tec_id = @tecnico_id
   AND o.peo_estado = 'pendente'
   AND o.peo_expira_em > NOW()
 ORDER BY o.peo_expira_em;


-- ============================================================
--  B. AGREGAÇÕES (GROUP BY, HAVING)
-- ============================================================

-- Q08 · Número de pedidos por estado
SELECT ped_estado AS estado, COUNT(*) AS total
  FROM pedido
 GROUP BY ped_estado
 ORDER BY total DESC;

-- Q09 · Pedidos concluídos e receita por categoria
SELECT c.cts_nome AS categoria,
       COUNT(p.ped_id)                       AS pedidos_concluidos,
       COALESCE(SUM(p.ped_preco_final), 0)   AS receita_total,
       ROUND(AVG(p.ped_preco_final), 2)      AS preco_medio
  FROM categoria_servico c
  LEFT JOIN pedido p ON p.ped_cts_id = c.cts_id AND p.ped_estado = 'concluido'
 GROUP BY c.cts_id, c.cts_nome
 ORDER BY receita_total DESC;

-- Q10 · Ganhos por prestador (inclui os que ainda não concluíram nenhum serviço)
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome, t.tec_especialidade AS especialidade,
       COUNT(p.ped_id)                     AS servicos_concluidos,
       COALESCE(SUM(p.ped_preco_final), 0) AS ganhos
  FROM tecnico t
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
  LEFT JOIN pedido p ON p.ped_tec_id = t.tec_id AND p.ped_estado = 'concluido'
 GROUP BY t.tec_id, u.uti_nome, t.tec_especialidade
 ORDER BY ganhos DESC;

-- Q11 · Prestadores com boa avaliação: média >= 4 e pelo menos 2 avaliações (HAVING)
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome,
       ROUND(AVG(a.ava_estrelas), 2) AS media_estrelas,
       COUNT(a.ava_id)               AS n_avaliacoes
  FROM avaliacao a
  JOIN tecnico t    ON t.tec_id = a.ava_tec_id
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
 GROUP BY t.tec_id, u.uti_nome
HAVING AVG(a.ava_estrelas) >= 4 AND COUNT(a.ava_id) >= 2
 ORDER BY media_estrelas DESC;

-- Q12 · Distribuição das avaliações (quantas de 1 a 5 estrelas)
SELECT ava_estrelas AS estrelas, COUNT(*) AS total
  FROM avaliacao
 GROUP BY ava_estrelas
 ORDER BY estrelas DESC;

-- Q13 · Pedidos criados por dia
SELECT DATE(ped_criado_em) AS dia, COUNT(*) AS pedidos
  FROM pedido
 GROUP BY DATE(ped_criado_em)
 ORDER BY dia DESC;

-- Q14 · Duração média do serviço (criação → conclusão), em minutos, por categoria
SELECT c.cts_nome AS categoria,
       COUNT(*) AS pedidos,
       ROUND(AVG(TIMESTAMPDIFF(MINUTE, p.ped_criado_em, p.ped_concluido_em)), 1) AS minutos_medios
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
 WHERE p.ped_estado = 'concluido' AND p.ped_concluido_em IS NOT NULL
 GROUP BY c.cts_id, c.cts_nome
 ORDER BY minutos_medios DESC;

-- Q15 · Estimativa vs preço final: desvio médio por categoria
--       (útil para afinar a fórmula de estimativa / o método numérico)
SELECT c.cts_nome AS categoria,
       ROUND(AVG(p.ped_preco_estimado), 2)                      AS estimado_medio,
       ROUND(AVG(p.ped_preco_final), 2)                         AS final_medio,
       ROUND(AVG(p.ped_preco_final - p.ped_preco_estimado), 2)  AS desvio_medio
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
 WHERE p.ped_estado = 'concluido'
   AND p.ped_preco_estimado IS NOT NULL AND p.ped_preco_final IS NOT NULL
 GROUP BY c.cts_id, c.cts_nome;

-- Q16 · Resumo do dia de um prestador (o que a app mostra no ecrã inicial)
SELECT t.tec_disponivel AS disponivel,
       t.tec_avaliacao_media AS avaliacao,
       (SELECT COUNT(*) FROM pedido p
         WHERE p.ped_tec_id = t.tec_id AND p.ped_estado = 'concluido'
           AND DATE(p.ped_concluido_em) = CURDATE())                      AS servicos_hoje,
       (SELECT COALESCE(SUM(p.ped_preco_final), 0) FROM pedido p
         WHERE p.ped_tec_id = t.tec_id AND p.ped_estado = 'concluido'
           AND DATE(p.ped_concluido_em) = CURDATE())                      AS ganhos_hoje,
       (SELECT COUNT(*) FROM pedido_oferta o
         WHERE o.peo_tec_id = t.tec_id AND o.peo_estado = 'pendente'
           AND o.peo_expira_em > NOW())                                   AS ofertas_pendentes
  FROM tecnico t
 WHERE t.tec_id = @tecnico_id;


-- ============================================================
--  C. SUBCONSULTAS (IN, EXISTS, correlacionadas)
-- ============================================================

-- Q17 · Clientes que nunca fizeram um pedido (NOT EXISTS)
SELECT cl.cli_id AS cliente_id, u.uti_nome AS nome, u.uti_email AS email
  FROM cliente cl
  JOIN utilizador u ON u.uti_id = cl.cli_uti_id
 WHERE NOT EXISTS (SELECT 1 FROM pedido p WHERE p.ped_cli_id = cl.cli_id);

-- Q18 · Prestadores sem nenhum serviço concluído
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome, t.tec_especialidade AS especialidade
  FROM tecnico t
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
 WHERE t.tec_id NOT IN (SELECT ped_tec_id FROM pedido
                         WHERE ped_estado = 'concluido' AND ped_tec_id IS NOT NULL);

-- Q19 · Pedidos concluídos ainda sem avaliação (a lembrar o cliente de avaliar)
SELECT p.ped_id AS id, c.cts_nome AS categoria, cu.uti_nome AS cliente, p.ped_concluido_em AS concluido_em
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  JOIN cliente cl          ON cl.cli_id = p.ped_cli_id
  JOIN utilizador cu       ON cu.uti_id = cl.cli_uti_id
  LEFT JOIN avaliacao a    ON a.ava_ped_id = p.ped_id
 WHERE p.ped_estado = 'concluido' AND a.ava_id IS NULL
 ORDER BY p.ped_concluido_em DESC;

-- Q20 · Pedidos concluídos acima do preço médio da sua categoria (subconsulta correlacionada)
SELECT p.ped_id AS id, c.cts_nome AS categoria, p.ped_preco_final AS preco_final,
       (SELECT ROUND(AVG(p2.ped_preco_final), 2)
          FROM pedido p2
         WHERE p2.ped_cts_id = p.ped_cts_id AND p2.ped_estado = 'concluido') AS media_da_categoria
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
 WHERE p.ped_estado = 'concluido'
   AND p.ped_preco_final > (SELECT AVG(p2.ped_preco_final)
                              FROM pedido p2
                             WHERE p2.ped_cts_id = p.ped_cts_id AND p2.ped_estado = 'concluido')
 ORDER BY p.ped_preco_final DESC;

-- Q21 · Prestador com mais ganhos (o mais bem-sucedido)
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome, SUM(p.ped_preco_final) AS ganhos
  FROM tecnico t
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
  JOIN pedido p     ON p.ped_tec_id = t.tec_id AND p.ped_estado = 'concluido'
 GROUP BY t.tec_id, u.uti_nome
 ORDER BY ganhos DESC
 LIMIT 1;

-- Q22 · Clientes com mais de um pedido concluído (clientes recorrentes)
SELECT cl.cli_id AS cliente_id, u.uti_nome AS nome, COUNT(*) AS pedidos_concluidos
  FROM cliente cl
  JOIN utilizador u ON u.uti_id = cl.cli_uti_id
  JOIN pedido p     ON p.ped_cli_id = cl.cli_id AND p.ped_estado = 'concluido'
 GROUP BY cl.cli_id, u.uti_nome
HAVING COUNT(*) > 1;

-- Q23 · Prestadores já avaliados por um cliente (para marcar como favoritos)
SELECT DISTINCT t.tec_id AS tecnico_id, u.uti_nome AS nome, t.tec_especialidade AS especialidade,
       a.ava_estrelas AS estrelas
  FROM avaliacao a
  JOIN tecnico t    ON t.tec_id = a.ava_tec_id
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
 WHERE a.ava_cli_id = @cliente_id
 ORDER BY a.ava_estrelas DESC;


-- ============================================================
--  D. ATRIBUIÇÃO DO PRESTADOR MAIS PRÓXIMO (usada pela API)
-- ============================================================

-- Q24 · Prestador livre, da categoria certa, mais próximo do pedido.
--       Distância pela fórmula de Haversine (km); raio da Terra = 6371 km.
--       A posição atual do técnico está em utilizador (uti_latitude / uti_longitude).
--       Exclui quem não está disponível, não tem localização ou já tem um serviço ativo.
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome, t.tec_especialidade AS especialidade,
       ROUND(6371 * 2 * ASIN(SQRT(
             POWER(SIN(RADIANS(u.uti_latitude - @lat) / 2), 2) +
             COS(RADIANS(@lat)) * COS(RADIANS(u.uti_latitude)) *
             POWER(SIN(RADIANS(u.uti_longitude - @lng) / 2), 2)
       )), 2) AS distancia_km
  FROM tecnico t
  JOIN utilizador u        ON u.uti_id = t.tec_uti_id
  JOIN categoria_servico c ON c.cts_id = @categoria_id AND t.tec_especialidade = c.cts_nome
 WHERE t.tec_disponivel = 1
   AND u.uti_latitude IS NOT NULL AND u.uti_longitude IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM pedido p
                    WHERE p.ped_tec_id = t.tec_id
                      AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso'))
 ORDER BY distancia_km ASC
 LIMIT 1;

-- Q25 · Todos os prestadores candidatos para um pedido, ordenados por distância
--       (a mesma regra do Q24, mas sem LIMIT): usada na reatribuição ao seguinte
--       quando o primeiro não responde. Exclui quem já recebeu uma oferta para
--       este pedido (recusada, expirada ou ainda pendente).
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome,
       ROUND(6371 * 2 * ASIN(SQRT(
             POWER(SIN(RADIANS(u.uti_latitude - @lat) / 2), 2) +
             COS(RADIANS(@lat)) * COS(RADIANS(u.uti_latitude)) *
             POWER(SIN(RADIANS(u.uti_longitude - @lng) / 2), 2)
       )), 2) AS distancia_km
  FROM tecnico t
  JOIN utilizador u        ON u.uti_id = t.tec_uti_id
  JOIN categoria_servico c ON c.cts_id = @categoria_id AND t.tec_especialidade = c.cts_nome
 WHERE t.tec_disponivel = 1
   AND u.uti_latitude IS NOT NULL AND u.uti_longitude IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM pedido p
                    WHERE p.ped_tec_id = t.tec_id
                      AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso'))
   AND NOT EXISTS (SELECT 1 FROM pedido_oferta o
                    WHERE o.peo_tec_id = t.tec_id AND o.peo_ped_id = @pedido_espera)
 ORDER BY distancia_km ASC;

-- Q26 · Estimativa de preço e tempo de chegada para o prestador elegível mais próximo
--       (fórmula provisória: preço base + 1,5 €/km; tempo a 30 km/h + 5 min)
SELECT c.cts_nome AS categoria,
       ROUND(prox.distancia_km, 2)                                 AS distancia_km,
       ROUND(c.cts_preco_base + prox.distancia_km * 1.5, 2)        AS preco_estimado,
       GREATEST(5, ROUND(prox.distancia_km / 30 * 60) + 5)         AS tempo_chegada_min
  FROM categoria_servico c
  JOIN (SELECT t.tec_especialidade AS especialidade,
               MIN(6371 * 2 * ASIN(SQRT(
                   POWER(SIN(RADIANS(u.uti_latitude - @lat) / 2), 2) +
                   COS(RADIANS(@lat)) * COS(RADIANS(u.uti_latitude)) *
                   POWER(SIN(RADIANS(u.uti_longitude - @lng) / 2), 2)))) AS distancia_km
          FROM tecnico t
          JOIN utilizador u ON u.uti_id = t.tec_uti_id
         WHERE t.tec_disponivel = 1
           AND u.uti_latitude IS NOT NULL AND u.uti_longitude IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM pedido p
                            WHERE p.ped_tec_id = t.tec_id
                              AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso'))
         GROUP BY t.tec_especialidade) prox ON prox.especialidade = c.cts_nome
 WHERE c.cts_id = @categoria_id;


-- ============================================================
--  E. VISTAS (views)
-- ============================================================

-- Pedido com todos os dados juntos (evita repetir os JOIN em cada consulta)
CREATE OR REPLACE VIEW v_pedido_detalhe AS
SELECT p.ped_id AS pedido_id, p.ped_estado AS estado,
       p.ped_criado_em AS criado_em, p.ped_concluido_em AS concluido_em,
       p.ped_preco_estimado AS preco_estimado, p.ped_preco_final AS preco_final,
       c.cts_nome  AS categoria,
       cu.uti_nome AS cliente,
       tu.uti_nome AS prestador,
       a.ava_estrelas AS estrelas,
       pg.pag_metodo  AS metodo_pagamento,
       pg.pag_valor   AS valor_pago,
       (SELECT COUNT(*) FROM foto_pedido fp WHERE fp.fop_ped_id = p.ped_id) AS n_fotos
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  JOIN cliente cl          ON cl.cli_id = p.ped_cli_id
  JOIN utilizador cu       ON cu.uti_id = cl.cli_uti_id
  LEFT JOIN tecnico t      ON t.tec_id = p.ped_tec_id
  LEFT JOIN utilizador tu  ON tu.uti_id = t.tec_uti_id
  LEFT JOIN avaliacao a    ON a.ava_ped_id = p.ped_id
  LEFT JOIN pagamento pg   ON pg.pag_ped_id = p.ped_id;

-- Desempenho de cada prestador
CREATE OR REPLACE VIEW v_desempenho_tecnico AS
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome, t.tec_especialidade AS especialidade,
       COUNT(CASE WHEN p.ped_estado = 'concluido' THEN 1 END)                        AS servicos_concluidos,
       COALESCE(SUM(CASE WHEN p.ped_estado = 'concluido' THEN p.ped_preco_final END), 0) AS ganhos,
       ROUND(AVG(a.ava_estrelas), 2)                                                 AS media_estrelas,
       COUNT(a.ava_id)                                                               AS n_avaliacoes
  FROM tecnico t
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
  LEFT JOIN pedido p    ON p.ped_tec_id = t.tec_id
  LEFT JOIN avaliacao a ON a.ava_ped_id = p.ped_id
 GROUP BY t.tec_id, u.uti_nome, t.tec_especialidade;

-- Q27 · Pedidos concluídos, com a vista de detalhe
SELECT * FROM v_pedido_detalhe WHERE estado = 'concluido' ORDER BY concluido_em DESC;

-- Q28 · Ranking de prestadores, com a vista de desempenho
SELECT * FROM v_desempenho_tecnico ORDER BY ganhos DESC, media_estrelas DESC;


-- ============================================================
--  F. VERIFICAÇÕES DE INTEGRIDADE (devem devolver 0 linhas)
-- ============================================================

-- Q29 · Pedido com técnico mas ainda em "criado", ou sem técnico mas já em andamento
SELECT ped_id AS id, ped_estado AS estado, ped_tec_id AS tecnico_id
  FROM pedido
 WHERE (ped_estado = 'criado' AND ped_tec_id IS NOT NULL)
    OR (ped_estado IN ('atribuido','a_caminho','no_local','em_curso','concluido') AND ped_tec_id IS NULL);

-- Q30 · Pedidos concluídos sem preço final ou sem data de conclusão
SELECT ped_id AS id, ped_estado AS estado, ped_preco_final AS preco_final, ped_concluido_em AS concluido_em
  FROM pedido
 WHERE ped_estado = 'concluido' AND (ped_preco_final IS NULL OR ped_concluido_em IS NULL);

-- Q31 · Avaliações de pedidos que não estão concluídos
SELECT a.ava_id AS id, a.ava_ped_id AS pedido_id, p.ped_estado AS estado
  FROM avaliacao a
  JOIN pedido p ON p.ped_id = a.ava_ped_id
 WHERE p.ped_estado <> 'concluido';

-- Q32 · Prestadores com mais de um serviço ativo em simultâneo
SELECT ped_tec_id AS tecnico_id, COUNT(*) AS servicos_ativos
  FROM pedido
 WHERE ped_estado IN ('atribuido','a_caminho','no_local','em_curso')
   AND ped_tec_id IS NOT NULL
 GROUP BY ped_tec_id
HAVING COUNT(*) > 1;

-- Q33 · Prestadores cuja avaliação média guardada não coincide com a média real
--       (tec_avaliacao_media é DECIMAL(2,1), por isso compara-se com 1 casa decimal)
SELECT t.tec_id AS tecnico_id, t.tec_avaliacao_media AS guardada,
       ROUND(AVG(a.ava_estrelas), 1)        AS real_calculada
  FROM tecnico t
  JOIN avaliacao a ON a.ava_tec_id = t.tec_id
 GROUP BY t.tec_id, t.tec_avaliacao_media
HAVING t.tec_avaliacao_media IS NULL OR t.tec_avaliacao_media <> ROUND(AVG(a.ava_estrelas), 1);


-- ============================================================
--  G. OPERAÇÕES DO BACKEND (INSERT / UPDATE)
--     Corre dentro de uma transação que termina em ROLLBACK:
--     mostra o efeito de cada passo, mas NÃO altera os dados.
--     Para aplicar de verdade, troca o ROLLBACK final por COMMIT.
--     Se alguma instrução falhar a meio, executa ROLLBACK; à mão para não
--     deixar a transação aberta.
-- ============================================================
START TRANSACTION;

-- Pedido de exemplo a trabalhar: o pedido "criado" mais antigo (menor id) para o qual
-- existe um prestador elegível (disponível, com localização, da especialidade certa e livre).
-- No populate.sql é o pedido 19 (Eletricidade); o pedido 3 (Pintura) fica de fora
-- porque o único pintor (Fábio) está ocupado.
SET @pedido_novo = (SELECT MIN(p.ped_id)
                      FROM pedido p
                      JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
                     WHERE p.ped_estado = 'criado'
                       AND EXISTS (SELECT 1 FROM tecnico t
                                     JOIN utilizador u ON u.uti_id = t.tec_uti_id
                                    WHERE t.tec_especialidade = c.cts_nome
                                      AND t.tec_disponivel = 1
                                      AND u.uti_latitude IS NOT NULL
                                      AND NOT EXISTS (SELECT 1 FROM pedido p2
                                                       WHERE p2.ped_tec_id = t.tec_id
                                                         AND p2.ped_estado IN ('atribuido','a_caminho','no_local','em_curso'))));
SET @lat_novo = (SELECT ped_latitude  FROM pedido WHERE ped_id = @pedido_novo);
SET @lng_novo = (SELECT ped_longitude FROM pedido WHERE ped_id = @pedido_novo);

-- Prestador elegível mais próximo desse pedido (a mesma regra do Q24)
SET @tecnico_novo = (SELECT t.tec_id
                       FROM tecnico t
                       JOIN utilizador u        ON u.uti_id = t.tec_uti_id
                       JOIN pedido pn           ON pn.ped_id = @pedido_novo
                       JOIN categoria_servico c ON c.cts_id = pn.ped_cts_id AND t.tec_especialidade = c.cts_nome
                      WHERE t.tec_disponivel = 1
                        AND u.uti_latitude IS NOT NULL AND u.uti_longitude IS NOT NULL
                        AND NOT EXISTS (SELECT 1 FROM pedido p
                                         WHERE p.ped_tec_id = t.tec_id
                                           AND p.ped_estado IN ('atribuido','a_caminho','no_local','em_curso'))
                      ORDER BY 6371 * 2 * ASIN(SQRT(
                               POWER(SIN(RADIANS(u.uti_latitude - @lat_novo) / 2), 2) +
                               COS(RADIANS(@lat_novo)) * COS(RADIANS(u.uti_latitude)) *
                               POWER(SIN(RADIANS(u.uti_longitude - @lng_novo) / 2), 2)))
                      LIMIT 1);

-- Q34 · Enviar a oferta ao prestador (60 s para responder), registar a aceitação
--       e atribuir o pedido (só se ainda estiver "criado": evita corridas)
INSERT INTO pedido_oferta (peo_ped_id, peo_tec_id, peo_estado, peo_expira_em)
VALUES (@pedido_novo, @tecnico_novo, 'pendente', NOW() + INTERVAL 60 SECOND);

UPDATE pedido_oferta
   SET peo_estado = 'aceite', peo_respondida_em = NOW()
 WHERE peo_ped_id = @pedido_novo AND peo_tec_id = @tecnico_novo
   AND peo_estado = 'pendente' AND peo_expira_em > NOW();

UPDATE pedido
   SET ped_tec_id = @tecnico_novo, ped_estado = 'atribuido'
 WHERE ped_id = @pedido_novo AND ped_estado = 'criado'
   AND @tecnico_novo IS NOT NULL;

-- Q35 · Transição de estado segura: só avança se o estado atual for o esperado
UPDATE pedido
   SET ped_estado = 'a_caminho'
 WHERE ped_id = @pedido_novo AND ped_estado IN ('atribuido');

-- Q36 · Concluir o serviço com o valor final
UPDATE pedido
   SET ped_estado = 'concluido', ped_preco_final = 75.00, ped_concluido_em = NOW()
 WHERE ped_id = @pedido_novo AND ped_estado IN ('no_local','em_curso');
--  (0 linhas afetadas aqui: o pedido ainda está "a_caminho"; a transição inválida é rejeitada.)

-- Q37 · Registar uma avaliação (1 por pedido concluído)
INSERT INTO avaliacao (ava_ped_id, ava_cli_id, ava_tec_id, ava_estrelas, ava_comentario)
SELECT p.ped_id, p.ped_cli_id, p.ped_tec_id, 5, 'Excelente serviço'
  FROM pedido p
  LEFT JOIN avaliacao a ON a.ava_ped_id = p.ped_id
 WHERE p.ped_estado = 'concluido' AND p.ped_tec_id IS NOT NULL AND a.ava_id IS NULL
 ORDER BY p.ped_id
 LIMIT 1;

-- Q38 · Recalcular a avaliação média de todos os prestadores avaliados
UPDATE tecnico t
   SET t.tec_avaliacao_media = (SELECT ROUND(AVG(a.ava_estrelas), 1)
                                  FROM avaliacao a WHERE a.ava_tec_id = t.tec_id)
 WHERE t.tec_id > 0   -- (necessário para o "Safe Updates" do Workbench aceitar o UPDATE)
   AND EXISTS (SELECT 1 FROM avaliacao a WHERE a.ava_tec_id = t.tec_id);

-- Q39 · Cancelar um pedido antes de o serviço começar
UPDATE pedido
   SET ped_estado = 'cancelado'
 WHERE ped_id = @pedido_novo AND ped_estado IN ('criado','atribuido','a_caminho','no_local');

-- Q40 · Marcar como expiradas as ofertas pendentes cujo prazo já passou
--       (substitui "marcar notificações como lidas"; a API corre-a antes de reatribuir)
UPDATE pedido_oferta
   SET peo_estado = 'expirada', peo_respondida_em = peo_expira_em
 WHERE peo_id > 0     -- (Safe Updates)
   AND peo_estado = 'pendente' AND peo_expira_em <= NOW();

-- Estado do pedido de exemplo dentro da transação
-- (acaba "cancelado" porque o passo Q39 o cancela)
SELECT ped_id AS id, ped_estado AS estado, ped_tec_id AS tecnico_id
  FROM pedido WHERE ped_id = @pedido_novo;

ROLLBACK;


-- ============================================================
--  H. PAGAMENTOS, FOTOS E OFERTAS
-- ============================================================

-- Q41 · Pagamentos por método (número, total e valor médio)
SELECT pag_metodo AS metodo,
       COUNT(*)                  AS pagamentos,
       SUM(pag_valor)            AS total,
       ROUND(AVG(pag_valor), 2)  AS valor_medio
  FROM pagamento
 GROUP BY pag_metodo
 ORDER BY total DESC;

-- Q42 · Pedidos concluídos ainda por pagar (LEFT JOIN … IS NULL)
SELECT p.ped_id AS id, cu.uti_nome AS cliente, tu.uti_nome AS prestador,
       p.ped_preco_final AS valor_a_pagar, p.ped_concluido_em AS concluido_em
  FROM pedido p
  JOIN cliente cl         ON cl.cli_id = p.ped_cli_id
  JOIN utilizador cu      ON cu.uti_id = cl.cli_uti_id
  JOIN tecnico t          ON t.tec_id = p.ped_tec_id
  JOIN utilizador tu      ON tu.uti_id = t.tec_uti_id
  LEFT JOIN pagamento pg  ON pg.pag_ped_id = p.ped_id
 WHERE p.ped_estado = 'concluido' AND pg.pag_id IS NULL;

-- Q43 · Receita recebida por semana (pagamentos efetivos)
SELECT YEARWEEK(pag_pagamento_em, 3)  AS semana_iso,
       MIN(DATE(pag_pagamento_em))    AS primeiro_dia,
       COUNT(*)                       AS pagamentos,
       SUM(pag_valor)                 AS receita
  FROM pagamento
 GROUP BY YEARWEEK(pag_pagamento_em, 3)
 ORDER BY semana_iso DESC;

-- Q44 · Fotografias de um pedido, com quem as enviou
SELECT f.fot_id AS foto_id, f.fot_url AS url, u.uti_nome AS enviada_por, f.fot_criado_em AS criada_em
  FROM foto_pedido fp
  JOIN foto f            ON f.fot_id = fp.fop_fot_id
  LEFT JOIN utilizador u ON u.uti_id = f.fot_uti_id
 WHERE fp.fop_ped_id = @pedido_id
 ORDER BY f.fot_criado_em;

-- Q45 · Pedidos com fotografias e número de fotos por pedido
SELECT p.ped_id AS pedido_id, c.cts_nome AS categoria, p.ped_estado AS estado,
       COUNT(fp.fop_id) AS n_fotos
  FROM pedido p
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  JOIN foto_pedido fp      ON fp.fop_ped_id = p.ped_id
 GROUP BY p.ped_id, c.cts_nome, p.ped_estado
 ORDER BY n_fotos DESC, p.ped_id;

-- Q46 · Ofertas por prestador: aceites, recusadas, expiradas e taxa de aceitação
--       (só contam as ofertas já respondidas ou expiradas)
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome,
       SUM(o.peo_estado = 'aceite')    AS aceites,
       SUM(o.peo_estado = 'recusada')  AS recusadas,
       SUM(o.peo_estado = 'expirada')  AS expiradas,
       SUM(o.peo_estado = 'pendente')  AS pendentes,
       ROUND(100 * SUM(o.peo_estado = 'aceite')
             / NULLIF(SUM(o.peo_estado <> 'pendente'), 0), 1) AS taxa_aceitacao_pct
  FROM tecnico t
  JOIN utilizador u     ON u.uti_id = t.tec_uti_id
  JOIN pedido_oferta o  ON o.peo_tec_id = t.tec_id
 GROUP BY t.tec_id, u.uti_nome
 ORDER BY taxa_aceitacao_pct DESC, aceites DESC;

-- Q47 · Tempo médio de resposta às ofertas aceites, por prestador (em segundos)
SELECT t.tec_id AS tecnico_id, u.uti_nome AS nome,
       COUNT(*) AS ofertas_aceites,
       ROUND(AVG(TIMESTAMPDIFF(SECOND, o.peo_criada_em, o.peo_respondida_em)), 1) AS segundos_medios
  FROM pedido_oferta o
  JOIN tecnico t    ON t.tec_id = o.peo_tec_id
  JOIN utilizador u ON u.uti_id = t.tec_uti_id
 WHERE o.peo_estado = 'aceite' AND o.peo_respondida_em IS NOT NULL
 GROUP BY t.tec_id, u.uti_nome
 ORDER BY segundos_medios;

-- Q48 · Ranking de prestadores dentro de cada especialidade (função de janela)
--       RANK() reinicia em cada especialidade; quem não tem avaliações fica no fim.
SELECT t.tec_especialidade AS especialidade, u.uti_nome AS nome,
       t.tec_avaliacao_media AS avaliacao,
       COUNT(p.ped_id) AS servicos_concluidos,
       RANK() OVER (PARTITION BY t.tec_especialidade
                    ORDER BY t.tec_avaliacao_media IS NULL, t.tec_avaliacao_media DESC,
                             COUNT(p.ped_id) DESC) AS posicao
  FROM tecnico t
  JOIN utilizador u  ON u.uti_id = t.tec_uti_id
  LEFT JOIN pedido p ON p.ped_tec_id = t.tec_id AND p.ped_estado = 'concluido'
 GROUP BY t.tec_id, t.tec_especialidade, u.uti_nome, t.tec_avaliacao_media
 ORDER BY especialidade, posicao;


-- ============================================================
--  I. VERIFICAÇÕES DE INTEGRIDADE DAS NOVAS TABELAS (devem devolver 0 linhas)
-- ============================================================

-- Q49 · Pagamentos de pedidos não concluídos ou com valor diferente do preço final
SELECT pg.pag_id AS pagamento_id, pg.pag_ped_id AS pedido_id, p.ped_estado AS estado,
       pg.pag_valor AS valor_pago, p.ped_preco_final AS preco_final
  FROM pagamento pg
  JOIN pedido p ON p.ped_id = pg.pag_ped_id
 WHERE p.ped_estado <> 'concluido'
    OR p.ped_preco_final IS NULL
    OR pg.pag_valor <> p.ped_preco_final;

-- Q50 · Ofertas aceites cujo técnico não é o técnico atribuído ao pedido,
--       ou pedidos com mais de uma oferta aceite
SELECT o.peo_ped_id AS pedido_id, o.peo_tec_id AS tecnico_oferta, p.ped_tec_id AS tecnico_pedido,
       'tecnico diferente' AS problema
  FROM pedido_oferta o
  JOIN pedido p ON p.ped_id = o.peo_ped_id
 WHERE o.peo_estado = 'aceite' AND NOT (o.peo_tec_id <=> p.ped_tec_id)
   AND p.ped_estado <> 'cancelado'
UNION ALL
SELECT peo_ped_id, NULL, NULL, CONCAT(COUNT(*), ' ofertas aceites')
  FROM pedido_oferta
 WHERE peo_estado = 'aceite'
 GROUP BY peo_ped_id
HAVING COUNT(*) > 1;

-- Q51 · Ofertas enviadas a técnicos de outra especialidade que não a do pedido
SELECT o.peo_id AS oferta_id, o.peo_ped_id AS pedido_id, c.cts_nome AS categoria,
       t.tec_especialidade AS especialidade_tecnico
  FROM pedido_oferta o
  JOIN pedido p            ON p.ped_id = o.peo_ped_id
  JOIN categoria_servico c ON c.cts_id = p.ped_cts_id
  JOIN tecnico t           ON t.tec_id = o.peo_tec_id
 WHERE t.tec_especialidade <> c.cts_nome;

-- Q52 · Fotografias sem nenhum pedido associado (órfãs)
SELECT f.fot_id AS foto_id, f.fot_url AS url, f.fot_criado_em AS criada_em
  FROM foto f
 WHERE NOT EXISTS (SELECT 1 FROM foto_pedido fp WHERE fp.fop_fot_id = f.fot_id);


-- ============================================================
--  J. OPERAÇÕES DO BACKEND NAS NOVAS TABELAS
--     Também dentro de uma transação terminada em ROLLBACK.
-- ============================================================
START TRANSACTION;

-- Q53 · Registar o pagamento de um pedido concluído ainda por pagar
--       (o valor vem sempre do preço final; o UNIQUE em pag_ped_id impede pagar duas vezes)
INSERT INTO pagamento (pag_ped_id, pag_valor, pag_metodo)
SELECT p.ped_id, p.ped_preco_final, 'MBWay'
  FROM pedido p
  LEFT JOIN pagamento pg ON pg.pag_ped_id = p.ped_id
 WHERE p.ped_estado = 'concluido' AND p.ped_preco_final IS NOT NULL AND pg.pag_id IS NULL
 ORDER BY p.ped_id
 LIMIT 1;

-- Q54 · Anexar uma fotografia a um pedido (foto + associação na tabela foto_pedido)
INSERT INTO foto (fot_url, fot_uti_id)
VALUES (CONCAT(UUID(), '.jpg'), @utilizador_id);
INSERT INTO foto_pedido (fop_fot_id, fop_ped_id)
VALUES (LAST_INSERT_ID(), @pedido_id);

-- Q55 · Recusar uma oferta pendente: a oferta fica "recusada" e o pedido volta a
--       "criado", sem técnico, para a API passar ao candidato seguinte (ver Q25).
--       No populate.sql é a oferta do pedido 17 (Fábio).
SELECT peo_id, peo_ped_id, peo_tec_id INTO @oferta_rec, @pedido_rec, @tecnico_rec
  FROM pedido_oferta
 WHERE peo_estado = 'pendente' AND peo_expira_em > NOW()
 ORDER BY peo_expira_em
 LIMIT 1;

UPDATE pedido_oferta
   SET peo_estado = 'recusada', peo_respondida_em = NOW()
 WHERE peo_id = @oferta_rec AND peo_estado = 'pendente';

UPDATE pedido
   SET ped_tec_id = NULL, ped_estado = 'criado'
 WHERE ped_id = @pedido_rec AND ped_tec_id = @tecnico_rec AND ped_estado = 'atribuido';

-- Efeito dentro da transação
SELECT * FROM v_pedido_detalhe WHERE pedido_id IN (@pedido_id, @pedido_rec, 7);
SELECT peo_ped_id AS pedido_id, peo_tec_id AS tecnico_id, peo_estado AS estado
  FROM pedido_oferta WHERE peo_estado IN ('pendente','recusada');

ROLLBACK;
