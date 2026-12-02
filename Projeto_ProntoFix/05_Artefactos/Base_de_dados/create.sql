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


    PRIMARY KEY (cli_id),
    CONSTRAINT fk_cliente_utilizador
        FOREIGN KEY (cli_uti_id) REFERENCES utilizador(uti_id)
        ON DELETE CASCADE ON UPDATE CASCADE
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
    tec_avaliacao_media  DECIMAL(3,2)     NULL,            -- o  (0.00 a 5.00)
    tec_disponivel       TINYINT(1)   NOT NULL DEFAULT 1,  -- *
    tec_foto_url         VARCHAR(500)     NULL,            -- o
    tec_latitude         DECIMAL(9,6)     NULL,            -- o  localização atual (atribuição e mapa)
    tec_longitude        DECIMAL(9,6)     NULL,            -- o
    tec_localizacao_em   DATETIME         NULL,            -- o  quando foi atualizada

    PRIMARY KEY (tec_id),
    CONSTRAINT fk_tecnico_utilizador
        FOREIGN KEY (tec_uti_id) REFERENCES utilizador(uti_id)
        ON DELETE CASCADE ON UPDATE CASCADE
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
    ped_foto_url     VARCHAR(500)     NULL,               -- o
    ped_morada       VARCHAR(255)     NULL,               -- o  morada do serviço
    ped_latitude     DECIMAL(9,6)     NULL,               -- o  local do serviço
    ped_longitude    DECIMAL(9,6)     NULL,               -- o
    ped_estado       ENUM('criado','atribuido','a_caminho','no_local','em_curso','concluido','cancelado')
                              NOT NULL DEFAULT 'criado',
    ped_preco_estimado     DECIMAL(8,2)  NULL,            -- o  estimativa mostrada ao cliente
    ped_tempo_estimado_min INT           NULL,            -- o  chegada prevista, em minutos
    ped_preco_final  DECIMAL(8,2)     NULL,               -- o  (definido após conclusão)
    ped_codigo_qr    CHAR(36)         NULL,               -- o  confirmação de chegada
    ped_criado_em    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ped_concluido_em DATETIME         NULL,               -- o

    PRIMARY KEY (ped_id),
    CONSTRAINT fk_pedido_cliente
        FOREIGN KEY (ped_cli_id)   REFERENCES cliente(cli_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_pedido_tecnico
        FOREIGN KEY (ped_tec_id)   REFERENCES tecnico(tec_id)
        ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT fk_pedido_categoria
        FOREIGN KEY (ped_cts_id) REFERENCES categoria_servico(cts_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
);

-- ─────────────────────────────────────────────
--  6. avaliacao
--     Avaliação deixada pelo cliente após conclusão.
--     pedido_id  → pedido.id   (1:1 opcional — nem todo o pedido tem avaliação)
--     cliente_id → cliente.id
--     tecnico_id → tecnico.id
-- ─────────────────────────────────────────────
CREATE TABLE avaliacao (
    ava_id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
    ava_pedido_id   INT UNSIGNED NOT NULL UNIQUE,         -- *  FK → pedido  (1:1)
    ava_cliente_id  INT UNSIGNED NOT NULL,                -- *  FK → cliente
    ava_tecnico_id  INT UNSIGNED NOT NULL,                -- *  FK → tecnico
    ava_estrelas    TINYINT      NOT NULL,                -- *  1–5
    ava_comentario  TEXT             NULL,                -- o
    ava_criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (ava_id),
    CONSTRAINT fk_avaliacao_pedido
        FOREIGN KEY (ava_ped_id)  REFERENCES pedido(ped_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_avaliacao_cliente
        FOREIGN KEY (ava_cli_id) REFERENCES cliente(cli_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_avaliacao_tecnico
        FOREIGN KEY (ava_tec_id) REFERENCES tecnico(tec_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_estrelas CHECK (ava_estrelas BETWEEN 1 AND 5)
);

-- ─────────────────────────────────────────────
--  7. notificacao
--     Notificações enviadas a qualquer utilizador.
--     utilizador_id → utilizador.id  (1:N)
-- ─────────────────────────────────────────────
CREATE TABLE notificacao (
    not_id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    not_utilizador_id  INT UNSIGNED NOT NULL,             -- *  FK → utilizador
    not_titulo         VARCHAR(150) NOT NULL,             -- *
    not_mensagem       TEXT         NOT NULL,             -- *
    not_lida           TINYINT(1)   NOT NULL DEFAULT 0,   -- *  0=não lida, 1=lida
    not_enviada_em     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (not_id),
    CONSTRAINT fk_notificacao_utilizador
        FOREIGN KEY (not_uti_id) REFERENCES utilizador(uti_id)
        ON DELETE CASCADE ON UPDATE CASCADE
);

-- ─────────────────────────────────────────────
--  ÍNDICES adicionais (desempenho)
-- ─────────────────────────────────────────────
CREATE INDEX idx_pedido_estado      ON pedido(ped_estado);
CREATE INDEX idx_pedido_criado_em   ON pedido(ped_criado_em);
CREATE INDEX idx_notificacao_lida   ON notificacao(not_lida);
CREATE INDEX idx_tecnico_disponivel ON tecnico(tec_disponivel);

