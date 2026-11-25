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
