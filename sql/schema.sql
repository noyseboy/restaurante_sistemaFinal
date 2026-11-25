-- ============================================================
-- SISTEMA DE GERENCIAMENTO DE RESTAURANTE
-- Script de criação das tabelas (Modelo Relacional -> PostgreSQL)
-- ============================================================

DROP TABLE IF EXISTS PREPARA CASCADE;
DROP TABLE IF EXISTS CONTA CASCADE;
DROP TABLE IF EXISTS ITEM_PEDIDO CASCADE;
DROP TABLE IF EXISTS PEDIDO CASCADE;
DROP TABLE IF EXISTS MESA CASCADE;
DROP TABLE IF EXISTS ITEM_CARDAPIO CASCADE;
DROP TABLE IF EXISTS COZINHEIRO CASCADE;
DROP TABLE IF EXISTS GARCOM CASCADE;
DROP TABLE IF EXISTS CLIENTE CASCADE;

-- ------------------------------------------------------------
-- CLIENTE
-- ------------------------------------------------------------
CREATE TABLE CLIENTE (
    idCliente     SERIAL PRIMARY KEY,
    nome          VARCHAR(100) NOT NULL,
    telefone      VARCHAR(20),
    email         VARCHAR(100),
    dataCadastro  DATE NOT NULL DEFAULT CURRENT_DATE
);

-- ------------------------------------------------------------
-- GARCOM
-- ------------------------------------------------------------
CREATE TABLE GARCOM (
    idGarcom   SERIAL PRIMARY KEY,
    nome       VARCHAR(100) NOT NULL,
    cpf        VARCHAR(14) UNIQUE NOT NULL,
    turno      VARCHAR(20),
    telefone   VARCHAR(20)
);

-- ------------------------------------------------------------
-- COZINHEIRO
-- ------------------------------------------------------------
CREATE TABLE COZINHEIRO (
    idCozinheiro   SERIAL PRIMARY KEY,
    nome           VARCHAR(100) NOT NULL,
    cpf            VARCHAR(14) UNIQUE NOT NULL,
    especialidade  VARCHAR(50),
    turno          VARCHAR(20)
);

-- ------------------------------------------------------------
-- ITEM_CARDAPIO
-- ------------------------------------------------------------
CREATE TABLE ITEM_CARDAPIO (
    idItem       SERIAL PRIMARY KEY,
    nome         VARCHAR(100) NOT NULL,
    descricao    TEXT,
    preco        NUMERIC(10,2) NOT NULL CHECK (preco >= 0),
    categoria    VARCHAR(50),
    disponivel   BOOLEAN NOT NULL DEFAULT TRUE
);

-- ------------------------------------------------------------
-- MESA  (1:N com GARCOM)
-- ------------------------------------------------------------
CREATE TABLE MESA (
    idMesa       SERIAL PRIMARY KEY,
    numeroMesa   INT NOT NULL UNIQUE,
    capacidade   INT NOT NULL CHECK (capacidade > 0),
    status       VARCHAR(20) NOT NULL DEFAULT 'Livre',
    localizacao  VARCHAR(50),
    idGarcom     INT REFERENCES GARCOM(idGarcom) ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- PEDIDO  (1:N com CLIENTE e com MESA)
-- ------------------------------------------------------------
CREATE TABLE PEDIDO (
    idPedido       SERIAL PRIMARY KEY,
    dataPedido     DATE NOT NULL DEFAULT CURRENT_DATE,
    horaPedido     TIME NOT NULL DEFAULT CURRENT_TIME,
    statusPedido   VARCHAR(20) NOT NULL DEFAULT 'Em preparo',
    valorTotal     NUMERIC(10,2) NOT NULL DEFAULT 0,
    observacoes    TEXT,
    idCliente      INT REFERENCES CLIENTE(idCliente) ON DELETE SET NULL,
    idMesa         INT REFERENCES MESA(idMesa) ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- ITEM_PEDIDO  (tabela associativa PEDIDO x ITEM_CARDAPIO, com atributos)
-- ------------------------------------------------------------
CREATE TABLE ITEM_PEDIDO (
    idItemPedido    SERIAL PRIMARY KEY,
    quantidade      INT NOT NULL CHECK (quantidade > 0),
    precoUnitario   NUMERIC(10,2) NOT NULL,
    subtotal        NUMERIC(10,2) NOT NULL,
    observacao      TEXT,
    idPedido        INT NOT NULL REFERENCES PEDIDO(idPedido) ON DELETE CASCADE,
    idItem          INT NOT NULL REFERENCES ITEM_CARDAPIO(idItem)
);

-- ------------------------------------------------------------
-- CONTA  (1:1 com PEDIDO -> idPedido é UNIQUE)
-- ------------------------------------------------------------
CREATE TABLE CONTA (
    idConta          SERIAL PRIMARY KEY,
    valorTotal       NUMERIC(10,2) NOT NULL,
    formaPagamento   VARCHAR(20),
    dataEmissao      DATE NOT NULL DEFAULT CURRENT_DATE,
    statusPagamento  VARCHAR(20) NOT NULL DEFAULT 'Pendente',
    idPedido         INT NOT NULL UNIQUE REFERENCES PEDIDO(idPedido) ON DELETE CASCADE
);

-- ------------------------------------------------------------
-- PREPARA  (tabela associativa N:M entre COZINHEIRO e PEDIDO)
-- ------------------------------------------------------------
CREATE TABLE PREPARA (
    idCozinheiro   INT NOT NULL REFERENCES COZINHEIRO(idCozinheiro) ON DELETE CASCADE,
    idPedido       INT NOT NULL REFERENCES PEDIDO(idPedido) ON DELETE CASCADE,
    PRIMARY KEY (idCozinheiro, idPedido)
);

-- ------------------------------------------------------------
-- Índices auxiliares para as chaves estrangeiras mais consultadas
-- ------------------------------------------------------------
CREATE INDEX idx_mesa_garcom        ON MESA(idGarcom);
CREATE INDEX idx_pedido_cliente     ON PEDIDO(idCliente);
CREATE INDEX idx_pedido_mesa        ON PEDIDO(idMesa);
CREATE INDEX idx_itempedido_pedido  ON ITEM_PEDIDO(idPedido);
CREATE INDEX idx_itempedido_item    ON ITEM_PEDIDO(idItem);
