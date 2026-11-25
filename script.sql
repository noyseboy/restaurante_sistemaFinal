-- ============================================================
-- SCRIPT COMPLETO DA BASE DE DADOS - SISTEMA DE RESTAURANTE
-- Banco de Dados II - 2026.2
-- Crie o banco antes:  createdb -U postgres restaurante
-- Execute com:         psql -U postgres -d restaurante -f script.sql
-- (tabelas + functions + procedure + triggers + dados de exemplo)
-- ============================================================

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


-- ============================================================
-- OBJETOS PROGRAMÁVEIS: FUNCTIONS, PROCEDURE E TRIGGERS
-- Sistema de Gerenciamento de Restaurante
-- Execute DEPOIS de sql/schema.sql
-- ============================================================

-- ------------------------------------------------------------
-- FUNCTION 1 (escalar): calcula o total de um pedido
-- Usada pela PROCEDURE e pela TRIGGER de recálculo.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_calcular_total_pedido(p_id_pedido INT)
RETURNS NUMERIC(10,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC(10,2);
BEGIN
    SELECT COALESCE(SUM(subtotal), 0)
      INTO v_total
      FROM ITEM_PEDIDO
     WHERE idPedido = p_id_pedido;

    RETURN v_total;
END;
$$;

-- ------------------------------------------------------------
-- FUNCTION 2 (retorna tabela): faturamento por período
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_faturamento_periodo(
    p_data_inicio DATE,
    p_data_fim    DATE
)
RETURNS TABLE (
    data_emissao      DATE,
    quantidade_contas BIGINT,
    valor_total       NUMERIC(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT C.dataEmissao,
           COUNT(*),
           SUM(C.valorTotal)
      FROM CONTA C
     WHERE C.dataEmissao BETWEEN p_data_inicio AND p_data_fim
       AND C.statusPagamento = 'Pago'
     GROUP BY C.dataEmissao
     ORDER BY C.dataEmissao;
END;
$$;

-- ------------------------------------------------------------
-- FUNCTION 3 (retorna tabela): itens mais vendidos
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_itens_mais_vendidos(p_limite INT DEFAULT 5)
RETURNS TABLE (
    item               VARCHAR(100),
    quantidade_vendida BIGINT,
    valor_arrecadado   NUMERIC(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT I.nome,
           SUM(IP.quantidade),
           SUM(IP.subtotal)
      FROM ITEM_PEDIDO IP
      JOIN ITEM_CARDAPIO I ON I.idItem = IP.idItem
      JOIN PEDIDO P ON P.idPedido = IP.idPedido
     WHERE P.statusPedido <> 'Cancelado'
     GROUP BY I.nome
     ORDER BY SUM(IP.quantidade) DESC
     LIMIT p_limite;
END;
$$;

-- ------------------------------------------------------------
-- PROCEDURE: finaliza a venda de um pedido
--
-- Controla a transação manualmente:
--   1) VALIDAÇÕES (nada foi alterado ainda): pedido, itens, disponibilidade
--      e forma de pagamento -> falhou? ROLLBACK e mensagem de erro;
--   2) BLOCO DE ESCRITA com tratamento de exceção: atualiza o pedido,
--      emite a conta e libera a mesa. Se QUALQUER passo falhar (ou o total
--      for inválido), as alterações parciais são DESFEITAS -> ROLLBACK;
--   3) Tudo certo -> COMMIT.
-- Usa a FUNCTION fn_calcular_total_pedido para obter o total.
-- ------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_finalizar_pedido(
    p_id_pedido       INT,
    p_forma_pagamento VARCHAR,
    OUT p_id_conta    INT,
    OUT p_mensagem    TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status          VARCHAR(20);
    v_id_mesa         INT;
    v_qtd_itens       INT;
    v_qtd_indisp      INT;
    v_total           NUMERIC(10,2);
    v_conta_existente INT;
    v_erro            TEXT;
BEGIN
    p_id_conta := NULL;

    -- ---------- 1) VALIDAÇÕES ----------
    SELECT statusPedido, idMesa
      INTO v_status, v_id_mesa
      FROM PEDIDO
     WHERE idPedido = p_id_pedido;

    IF NOT FOUND THEN
        ROLLBACK;
        p_mensagem := 'ERRO: pedido ' || p_id_pedido || ' não encontrado. Venda cancelada.';
        RETURN;
    END IF;

    IF v_status = 'Cancelado' THEN
        ROLLBACK;
        p_mensagem := 'ERRO: pedido cancelado não pode ser finalizado. Venda cancelada.';
        RETURN;
    END IF;

    SELECT idConta INTO v_conta_existente
      FROM CONTA
     WHERE idPedido = p_id_pedido;

    IF FOUND THEN
        ROLLBACK;
        p_mensagem := 'ERRO: pedido já possui conta emitida (idConta = ' ||
                      v_conta_existente || '). Venda cancelada.';
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_qtd_itens
      FROM ITEM_PEDIDO
     WHERE idPedido = p_id_pedido;

    IF v_qtd_itens = 0 THEN
        ROLLBACK;
        p_mensagem := 'ERRO: pedido sem itens não pode ser finalizado. Venda cancelada.';
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_qtd_indisp
      FROM ITEM_PEDIDO IP
      JOIN ITEM_CARDAPIO I ON I.idItem = IP.idItem
     WHERE IP.idPedido = p_id_pedido
       AND I.disponivel = FALSE;

    IF v_qtd_indisp > 0 THEN
        ROLLBACK;
        p_mensagem := 'ERRO: pedido possui ' || v_qtd_indisp ||
                      ' item(ns) indisponível(is) no cardápio. Venda cancelada.';
        RETURN;
    END IF;

    IF p_forma_pagamento IS NULL OR TRIM(p_forma_pagamento) = '' THEN
        ROLLBACK;
        p_mensagem := 'ERRO: forma de pagamento não informada. Venda cancelada.';
        RETURN;
    END IF;

    v_total := fn_calcular_total_pedido(p_id_pedido);

    -- ---------- 2) BLOCO DE ESCRITA (com desfazer automático) ----------
    BEGIN
        UPDATE PEDIDO
           SET valorTotal   = v_total,
               statusPedido = 'Entregue'
         WHERE idPedido = p_id_pedido;

        INSERT INTO CONTA (valorTotal, formaPagamento, statusPagamento, idPedido)
        VALUES (v_total, p_forma_pagamento, 'Pago', p_id_pedido)
        RETURNING idConta INTO p_id_conta;

        IF v_id_mesa IS NOT NULL THEN
            UPDATE MESA SET status = 'Livre' WHERE idMesa = v_id_mesa;
        END IF;

        -- Regra de negócio verificada DEPOIS das alterações:
        -- não se fecha uma conta de valor zero.
        IF v_total <= 0 THEN
            RAISE EXCEPTION 'o total do pedido é R$ 0,00 (conta inválida)';
        END IF;
    EXCEPTION WHEN OTHERS THEN
        v_erro := SQLERRM;
    END;

    IF v_erro IS NOT NULL THEN
        ROLLBACK;   -- desfaz o UPDATE do pedido, a conta e a liberação da mesa
        p_id_conta := NULL;
        p_mensagem := 'ERRO: ' || v_erro || '. Alterações desfeitas. Venda cancelada.';
        RETURN;
    END IF;

    -- ---------- 3) SUCESSO ----------
    COMMIT;
    p_mensagem := 'OK: venda finalizada! Conta ' || p_id_conta ||
                  ' no valor de R$ ' || TO_CHAR(v_total, 'FM999999990.00') ||
                  ' paga via ' || p_forma_pagamento || '.';
END;
$$;

-- ------------------------------------------------------------
-- TRIGGER 1: mantém PEDIDO.valorTotal sincronizado com ITEM_PEDIDO
-- Dispara em INSERT, UPDATE e DELETE de itens do pedido.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_fn_atualiza_total_pedido()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        UPDATE PEDIDO
           SET valorTotal = fn_calcular_total_pedido(OLD.idPedido)
         WHERE idPedido = OLD.idPedido;
        RETURN OLD;
    END IF;

    UPDATE PEDIDO
       SET valorTotal = fn_calcular_total_pedido(NEW.idPedido)
     WHERE idPedido = NEW.idPedido;

    IF TG_OP = 'UPDATE' AND NEW.idPedido <> OLD.idPedido THEN
        UPDATE PEDIDO
           SET valorTotal = fn_calcular_total_pedido(OLD.idPedido)
         WHERE idPedido = OLD.idPedido;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_atualiza_total_pedido ON ITEM_PEDIDO;

CREATE TRIGGER trg_atualiza_total_pedido
AFTER INSERT OR UPDATE OR DELETE ON ITEM_PEDIDO
FOR EACH ROW
EXECUTE FUNCTION trg_fn_atualiza_total_pedido();

-- ------------------------------------------------------------
-- TRIGGER 2: mantém o status da MESA coerente com o PEDIDO
--   - ao criar pedido: mesa fica 'Ocupada';
--   - ao entregar/cancelar pedido: mesa fica 'Livre'.
-- ------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_fn_status_mesa()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.idMesa IS NOT NULL THEN
            IF NEW.statusPedido IN ('Entregue', 'Cancelado') THEN
                UPDATE MESA SET status = 'Livre' WHERE idMesa = NEW.idMesa;
            ELSE
                UPDATE MESA SET status = 'Ocupada' WHERE idMesa = NEW.idMesa;
            END IF;
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.statusPedido IN ('Entregue', 'Cancelado')
       AND OLD.statusPedido <> NEW.statusPedido THEN
        IF NEW.idMesa IS NOT NULL THEN
            UPDATE MESA SET status = 'Livre' WHERE idMesa = NEW.idMesa;
        END IF;
    ELSIF NEW.idMesa IS DISTINCT FROM OLD.idMesa THEN
        IF OLD.idMesa IS NOT NULL THEN
            UPDATE MESA SET status = 'Livre' WHERE idMesa = OLD.idMesa;
        END IF;
        IF NEW.idMesa IS NOT NULL THEN
            UPDATE MESA SET status = 'Ocupada' WHERE idMesa = NEW.idMesa;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_status_mesa ON PEDIDO;

CREATE TRIGGER trg_status_mesa
AFTER INSERT OR UPDATE ON PEDIDO
FOR EACH ROW
EXECUTE FUNCTION trg_fn_status_mesa();


-- ============================================================
-- DADOS DE EXEMPLO (opcional) - condizente com o relatório
-- Execute depois do schema.sql e do procedures.sql
-- ============================================================

INSERT INTO CLIENTE (nome, telefone, email, dataCadastro) VALUES
('Ana Souza',   '(11) 91234-5678', 'ana.souza@email.com',   '2026-01-10'),
('Carlos Lima', '(11) 99876-5432', 'carlos.lima@email.com', '2026-02-15');

INSERT INTO GARCOM (nome, cpf, turno, telefone) VALUES
('Pedro Alves',  '111.111.111-11', 'Manhã', '(11) 90000-1111'),
('Juliana Reis', '222.222.222-22', 'Noite',  '(11) 90000-2222');

INSERT INTO COZINHEIRO (nome, cpf, especialidade, turno) VALUES
('Marcos Silva', '333.333.333-33', 'Massas',    'Manhã'),
('Fernanda Dias','444.444.444-44', 'Grelhados', 'Noite');

INSERT INTO ITEM_CARDAPIO (nome, descricao, preco, categoria, disponivel) VALUES
('Filé à Parmegiana', 'Filé empanado com molho e queijo', 49.90, 'Prato Principal', TRUE),
('Risoto de Camarão',  'Risoto cremoso com camarões',      54.50, 'Prato Principal', TRUE),
('Suco Natural',       'Suco de frutas da estação',         9.90, 'Bebida',          TRUE);

INSERT INTO MESA (numeroMesa, capacidade, status, localizacao, idGarcom) VALUES
(4, 4, 'Ocupada', 'Salão principal', 1),
(7, 2, 'Livre',   'Varanda',         2);

INSERT INTO PEDIDO (dataPedido, horaPedido, statusPedido, valorTotal, observacoes, idCliente, idMesa) VALUES
('2026-07-11', '12:30', 'Em preparo', 59.80, 'Sem cebola', 1, 1),
('2026-07-11', '13:10', 'Entregue',   54.50, NULL,         2, 2);

INSERT INTO ITEM_PEDIDO (quantidade, precoUnitario, subtotal, observacao, idPedido, idItem) VALUES
(1, 49.90, 49.90, NULL, 1, 1),
(1, 9.90,   9.90, 'Sem gelo', 1, 3),
(1, 54.50, 54.50, NULL, 2, 2);

INSERT INTO CONTA (valorTotal, formaPagamento, dataEmissao, statusPagamento, idPedido) VALUES
(54.50, 'Cartão de crédito', '2026-07-11', 'Pago', 2);

INSERT INTO PREPARA (idCozinheiro, idPedido) VALUES
(1, 1),
(2, 2);
