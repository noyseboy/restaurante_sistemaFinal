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
