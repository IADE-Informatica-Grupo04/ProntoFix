CREATE DATABASE IF NOT EXISTS prontofix CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE prontofix;

-- ─────────────────────────────────────────────
--  1. utilizador
--     Entidade base de todos os utilizadores.
--     tipo: 'cliente' | 'tecnico' | 'admin'
-- ─────────────────────────────────────────────
CREATE TABLE utilizador (
    uti_id            INT UNSIGNED    NOT NULL AUTO_INCREMENT,
    uti_nome          VARCHAR(120)    NOT NULL,
    uti_email         VARCHAR(180)    NOT NULL UNIQUE,
    uti_password_hash VARCHAR(255)    NOT NULL,
    uti_telefone      VARCHAR(20)         NULL,           -- o  (opcional)
    uti_latitude       DECIMAL(9,6)     NULL,              -- o
    uti_longitude      DECIMAL(9,6)     NULL,              -- o
    uti_tipo          ENUM('cliente','tecnico','admin') NOT NULL,
    uti_criado_em     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (uti_id)
);

-- ─────────────────────────────────────────────
--  2. cliente
--     Especialização de utilizador (1:1 opcional).
--     utilizador_id → utilizador.id
-- ─────────────────────────────────────────────
CREATE TABLE cliente (
    cli_id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    cli_uti_id  INT UNSIGNED NOT NULL UNIQUE,      -- *  FK → utilizador
    cli_morada         VARCHAR(255)     NULL,              -- o
    PRIMARY KEY (cli_id)
);

-- ─────────────────────────────────────────────
--  3. tecnico
--     Especialização de utilizador (1:1 opcional).
--     utilizador_id → utilizador.id
-- ─────────────────────────────────────────────
CREATE TABLE tecnico (
    tec_id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
    tec_uti_id    INT UNSIGNED NOT NULL UNIQUE,    -- *  FK → utilizador
    tec_especialidade    VARCHAR(100) NOT NULL,            -- *
    tec_avaliacao_media  DECIMAL(2,1)     NULL,            -- o  (0.00 a 5.00)
    tec_disponivel       TINYINT(1)   NOT NULL DEFAULT 1,  -- * 
    tec_localizacao_em   DATETIME         NULL,            -- o  quando foi atualizada

    PRIMARY KEY (tec_id)
);

-- ─────────────────────────────────────────────
--  4. categoria_servico
--     Tipos de serviço disponíveis (ex: Eletricidade, Canalização).
-- ─────────────────────────────────────────────
CREATE TABLE categoria_servico (
    cts_id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    cts_nome       VARCHAR(80)  NOT NULL UNIQUE,          -- *
    cts_icone_url  VARCHAR(500)     NULL,                 -- o
    cts_preco_base DECIMAL(8,2) NOT NULL DEFAULT 40.00,   -- *  base da estimativa de preço

    PRIMARY KEY (cts_id)
);

-- ─────────────────────────────────────────────
--  5. pedido
--     Pedido de serviço feito por um cliente.
--     cli_id   → cliente.id      (1:N obrigatório)
--     tec_id   → tecnico.id      (1:N opcional — pode não ter técnico ainda)
--     cts_id → categoria_servico.id  (1:N obrigatório)
--     estado: 'criado' | 'atribuido' | 'a_caminho' | 'no_local' | 'em_curso'
--             | 'concluido' | 'cancelado'
--     codigo_qr: gerado por pedido; só o prestador atribuído o vê (confirma a chegada).
-- ─────────────────────────────────────────────
CREATE TABLE pedido (
    ped_id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ped_cli_id   INT UNSIGNED NOT NULL,               -- *  FK → cliente
    ped_tec_id   INT UNSIGNED     NULL,               -- o  FK → tecnico
    ped_cts_id INT UNSIGNED NOT NULL,               -- *  FK → categoria_servico
    ped_descricao    TEXT         NOT NULL,               -- *
    ped_morada       VARCHAR(255)     NULL,               -- o  morada do serviço
    ped_latitude     DECIMAL(9,6)     NULL,               -- o  local do serviço
    ped_longitude    DECIMAL(9,6)     NULL,               -- o
    ped_estado       ENUM('criado','atribuido','a_caminho','no_local','em_curso','concluido','cancelado')
                              NOT NULL DEFAULT 'criado',
    ped_preco_estimado     DECIMAL(8,2)  NULL,            -- o  estimativa mostrada ao cliente
    ped_tempo_estimado_min INT           NULL,            -- o  chegada prevista, em minutos
    ped_preco_final  DECIMAL(8,2)     NULL,               -- o  (definido após conclusão)
    ped_codigo_qr    CHAR(36)         NULL UNIQUE,               -- o  confirmação de chegada
    ped_criado_em    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ped_concluido_em DATETIME         NULL,               -- o

    PRIMARY KEY (ped_id)
    
);
CREATE TABLE foto(
    fot_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
    fot_url     VARCHAR(500) NOT NULL,
    fot_uti_id      INT UNSIGNED NULL, -- FK --> utilizador
    fot_criado_em   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,   

    PRIMARY KEY (fot_id)
);
CREATE TABLE foto_pedido(
    fop_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
    fop_fot_id  INT UNSIGNED NOT NULL,
    fop_ped_id  INT UNSIGNED NOT NULL,

    PRIMARY KEY (fop_id)
);
-- ─────────────────────────────────────────────
--  8. avaliacao
--     Avaliação deixada pelo cliente após conclusão.
--     pedido_id  → pedido.id   (1:1 opcional — nem todo o pedido tem avaliação)
--     cliente_id → cliente.id
--     tecnico_id → tecnico.id
-- ─────────────────────────────────────────────
CREATE TABLE avaliacao (
    ava_id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ava_ped_id   INT UNSIGNED NOT NULL UNIQUE,         -- *  FK → pedido  (1:1)
    ava_cli_id  INT UNSIGNED NOT NULL,                -- *  FK → cliente
    ava_tec_id  INT UNSIGNED NOT NULL,                -- *  FK → tecnico
    ava_estrelas    TINYINT      NOT NULL,                -- *  1–5
    ava_comentario  TEXT             NULL,                -- o
    ava_criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (ava_id)
   
);

CREATE TABLE pagamento (
    pag_id      INT UNSIGNED NOT NULL AUTO_INCREMENT,
    pag_valor DECIMAL(8,2) NOT NULL,
    pag_ped_id  INT UNSIGNED NOT NULL UNIQUE,
    pag_metodo  ENUM('MBWay','Cartao','Monetario') NOT NULL,
    pag_pagamento_em DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY(pag_id)
);

CREATE TABLE pedido_oferta (
    peo_id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
    peo_ped_id      INT UNSIGNED NOT NULL,
    peo_tec_id      INT UNSIGNED NOT NULL,
    peo_estado      ENUM('pendente','aceite','recusada','expirada') NOT NULL DEFAULT 'pendente',
    peo_criada_em       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    peo_expira_em       DATETIME NOT NULL,
    peo_respondida_em       DATETIME NULL,

    PRIMARY KEY (peo_id)
);

-- ─────────────────────────────────────────────
-- FOREIGN KEYS
-- ─────────────────────────────────────────────
ALTER TABLE tecnico
    ADD CONSTRAINT fk_tecnico_utilizador
    FOREIGN KEY (tec_uti_id) REFERENCES utilizador(uti_id)
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE cliente
    ADD CONSTRAINT fk_cliente_utilizador
    FOREIGN KEY (cli_uti_id) REFERENCES utilizador(uti_id)
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE pedido
    ADD CONSTRAINT fk_pedido_cliente
    FOREIGN KEY (ped_cli_id) REFERENCES cliente(cli_id)
    ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE pedido
    ADD CONSTRAINT fk_pedido_tecnico
    FOREIGN KEY (ped_tec_id)   REFERENCES tecnico(tec_id)
    ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE pedido    
    ADD CONSTRAINT fk_pedido_categoria
    FOREIGN KEY (ped_cts_id) REFERENCES categoria_servico(cts_id)
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE foto
    ADD CONSTRAINT fk_foto_utilizador
    FOREIGN KEY (fot_uti_id) REFERENCES utilizador(uti_id)
    ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE foto_pedido
    ADD CONSTRAINT fk_fotoPedido_foto
    FOREIGN KEY (fop_fot_id) REFERENCES foto(fot_id)
    ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE foto_pedido
    ADD CONSTRAINT fk_fotoPedido_pedido
    FOREIGN KEY (fop_ped_id) REFERENCES pedido(ped_id)
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE pedido_oferta
    ADD CONSTRAINT uq_oferta_pedido_tecnico UNIQUE (peo_ped_id, peo_tec_id);
ALTER TABLE pedido_oferta
    ADD CONSTRAINT fk_oferta_pedido  
    FOREIGN KEY (peo_ped_id)  REFERENCES pedido(ped_id)  
    ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE pedido_oferta
    ADD CONSTRAINT fk_oferta_tecnico 
    FOREIGN KEY (peo_tec_id) REFERENCES tecnico(tec_id) 
    ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE avaliacao
    ADD CONSTRAINT fk_avaliacao_pedido
    FOREIGN KEY (ava_ped_id)  REFERENCES pedido(ped_id)
    ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE avaliacao
    ADD CONSTRAINT fk_avaliacao_cliente
    FOREIGN KEY (ava_cli_id) REFERENCES cliente(cli_id)
    ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE avaliacao
    ADD CONSTRAINT fk_avaliacao_tecnico
    FOREIGN KEY (ava_tec_id) REFERENCES tecnico(tec_id)
    ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE avaliacao
    ADD CONSTRAINT chk_estrelas CHECK (ava_estrelas BETWEEN 1 AND 5);

ALTER TABLE pagamento
    ADD CONSTRAINT fk_pagamento_pedido
    FOREIGN KEY (pag_ped_id) REFERENCES pedido(ped_id)
    ON DELETE CASCADE ON UPDATE CASCADE;
-- ─────────────────────────────────────────────
--  ÍNDICES adicionais 
-- ─────────────────────────────────────────────
CREATE INDEX idx_pedido_estado      ON pedido(ped_estado);
CREATE INDEX idx_pedido_criado_em   ON pedido(ped_criado_em);
CREATE INDEX idx_tecnico_disponivel ON tecnico(tec_disponivel);
CREATE INDEX idx_oferta_estado_expira ON pedido_oferta(peo_estado, peo_expira_em);