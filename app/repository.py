"""
Camada de acesso a dados (repository).
Cada função corresponde a uma operação sobre uma tabela do
Sistema de Gerenciamento de Restaurante.
"""
from app.db import run_query, call_procedure


# =========================================================
# CLIENTE
# =========================================================
def listar_clientes():
    return run_query("SELECT * FROM CLIENTE ORDER BY idCliente;")


def criar_cliente(nome, telefone, email):
    return run_query(
        """INSERT INTO CLIENTE (nome, telefone, email)
           VALUES (%s, %s, %s) RETURNING idCliente;""",
        (nome, telefone, email), commit=True,
    )


def atualizar_cliente(id_cliente, nome, telefone, email):
    run_query(
        """UPDATE CLIENTE SET nome=%s, telefone=%s, email=%s
           WHERE idCliente=%s;""",
        (nome, telefone, email, id_cliente), fetch=False, commit=True,
    )


def deletar_cliente(id_cliente):
    run_query("DELETE FROM CLIENTE WHERE idCliente=%s;", (id_cliente,), fetch=False, commit=True)


# =========================================================
# GARCOM
# =========================================================
def listar_garcons():
    return run_query("SELECT * FROM GARCOM ORDER BY idGarcom;")


def criar_garcom(nome, cpf, turno, telefone):
    return run_query(
        """INSERT INTO GARCOM (nome, cpf, turno, telefone)
           VALUES (%s, %s, %s, %s) RETURNING idGarcom;""",
        (nome, cpf, turno, telefone), commit=True,
    )


def deletar_garcom(id_garcom):
    run_query("DELETE FROM GARCOM WHERE idGarcom=%s;", (id_garcom,), fetch=False, commit=True)


# =========================================================
# COZINHEIRO
# =========================================================
def listar_cozinheiros():
    return run_query("SELECT * FROM COZINHEIRO ORDER BY idCozinheiro;")


def criar_cozinheiro(nome, cpf, especialidade, turno):
    return run_query(
        """INSERT INTO COZINHEIRO (nome, cpf, especialidade, turno)
           VALUES (%s, %s, %s, %s) RETURNING idCozinheiro;""",
        (nome, cpf, especialidade, turno), commit=True,
    )


def deletar_cozinheiro(id_cozinheiro):
    run_query("DELETE FROM COZINHEIRO WHERE idCozinheiro=%s;", (id_cozinheiro,), fetch=False, commit=True)


# =========================================================
# ITEM_CARDAPIO
# =========================================================
def listar_itens_cardapio():
    return run_query("SELECT * FROM ITEM_CARDAPIO ORDER BY idItem;")


def criar_item_cardapio(nome, descricao, preco, categoria, disponivel=True):
    return run_query(
        """INSERT INTO ITEM_CARDAPIO (nome, descricao, preco, categoria, disponivel)
           VALUES (%s, %s, %s, %s, %s) RETURNING idItem;""",
        (nome, descricao, preco, categoria, disponivel), commit=True,
    )


def atualizar_disponibilidade_item(id_item, disponivel):
    run_query(
        "UPDATE ITEM_CARDAPIO SET disponivel=%s WHERE idItem=%s;",
        (disponivel, id_item), fetch=False, commit=True,
    )


def deletar_item_cardapio(id_item):
    run_query("DELETE FROM ITEM_CARDAPIO WHERE idItem=%s;", (id_item,), fetch=False, commit=True)


# =========================================================
# MESA
# =========================================================
def listar_mesas():
    return run_query(
        """SELECT M.*, G.nome AS nomeGarcom
           FROM MESA M LEFT JOIN GARCOM G ON M.idGarcom = G.idGarcom
           ORDER BY M.idMesa;"""
    )


def criar_mesa(numero_mesa, capacidade, status, localizacao, id_garcom):
    return run_query(
        """INSERT INTO MESA (numeroMesa, capacidade, status, localizacao, idGarcom)
           VALUES (%s, %s, %s, %s, %s) RETURNING idMesa;""",
        (numero_mesa, capacidade, status, localizacao, id_garcom), commit=True,
    )


def deletar_mesa(id_mesa):
    run_query("DELETE FROM MESA WHERE idMesa=%s;", (id_mesa,), fetch=False, commit=True)


# =========================================================
# PEDIDO
# =========================================================
def listar_pedidos():
    return run_query(
        """SELECT P.idPedido, P.dataPedido, P.horaPedido, P.statusPedido,
                  P.valorTotal, P.observacoes,
                  C.nome AS nomeCliente, M.numeroMesa
           FROM PEDIDO P
           LEFT JOIN CLIENTE C ON P.idCliente = C.idCliente
           LEFT JOIN MESA M ON P.idMesa = M.idMesa
           ORDER BY P.idPedido;"""
    )


def criar_pedido(id_cliente, id_mesa, observacoes=None):
    return run_query(
        """INSERT INTO PEDIDO (idCliente, idMesa, observacoes)
           VALUES (%s, %s, %s) RETURNING idPedido;""",
        (id_cliente, id_mesa, observacoes), commit=True,
    )


def atualizar_status_pedido(id_pedido, status):
    run_query(
        "UPDATE PEDIDO SET statusPedido=%s WHERE idPedido=%s;",
        (status, id_pedido), fetch=False, commit=True,
    )


def deletar_pedido(id_pedido):
    run_query("DELETE FROM PEDIDO WHERE idPedido=%s;", (id_pedido,), fetch=False, commit=True)


# =========================================================
# ITEM_PEDIDO
# =========================================================
def listar_itens_pedido(id_pedido=None):
    if id_pedido:
        return run_query(
            """SELECT IP.*, I.nome AS nomeItem
               FROM ITEM_PEDIDO IP JOIN ITEM_CARDAPIO I ON IP.idItem = I.idItem
               WHERE IP.idPedido=%s ORDER BY IP.idItemPedido;""",
            (id_pedido,),
        )
    return run_query(
        """SELECT IP.*, I.nome AS nomeItem
           FROM ITEM_PEDIDO IP JOIN ITEM_CARDAPIO I ON IP.idItem = I.idItem
           ORDER BY IP.idPedido, IP.idItemPedido;"""
    )


def adicionar_item_pedido(id_pedido, id_item, quantidade, observacao=None):
    preco = run_query("SELECT preco FROM ITEM_CARDAPIO WHERE idItem=%s;", (id_item,))[0]["preco"]
    subtotal = float(preco) * quantidade
    return run_query(
        """INSERT INTO ITEM_PEDIDO (quantidade, precoUnitario, subtotal, observacao, idPedido, idItem)
           VALUES (%s, %s, %s, %s, %s, %s) RETURNING idItemPedido;""",
        (quantidade, preco, subtotal, observacao, id_pedido, id_item), commit=True,
    )


def deletar_item_pedido(id_item_pedido, id_pedido):
    run_query("DELETE FROM ITEM_PEDIDO WHERE idItemPedido=%s;", (id_item_pedido,), fetch=False, commit=True)


# =========================================================
# CONTA
# =========================================================
def listar_contas():
    return run_query(
        """SELECT CT.*, P.idPedido, C.nome AS nomeCliente
           FROM CONTA CT
           JOIN PEDIDO P ON CT.idPedido = P.idPedido
           LEFT JOIN CLIENTE C ON P.idCliente = C.idCliente
           ORDER BY CT.idConta;"""
    )


def emitir_conta(id_pedido, forma_pagamento):
    valor = run_query("SELECT valorTotal FROM PEDIDO WHERE idPedido=%s;", (id_pedido,))[0]["valortotal"]
    return run_query(
        """INSERT INTO CONTA (valorTotal, formaPagamento, idPedido)
           VALUES (%s, %s, %s) RETURNING idConta;""",
        (valor, forma_pagamento, id_pedido), commit=True,
    )


def pagar_conta(id_conta):
    run_query(
        "UPDATE CONTA SET statusPagamento='Pago' WHERE idConta=%s;",
        (id_conta,), fetch=False, commit=True,
    )


# =========================================================
# PREPARA (N:M entre COZINHEIRO e PEDIDO)
# =========================================================
def listar_prepara():
    return run_query(
        """SELECT PR.idCozinheiro, CZ.nome AS nomeCozinheiro, PR.idPedido
           FROM PREPARA PR JOIN COZINHEIRO CZ ON PR.idCozinheiro = CZ.idCozinheiro
           ORDER BY PR.idPedido, PR.idCozinheiro;"""
    )


def atribuir_cozinheiro(id_cozinheiro, id_pedido):
    run_query(
        """INSERT INTO PREPARA (idCozinheiro, idPedido) VALUES (%s, %s)
           ON CONFLICT DO NOTHING;""",
        (id_cozinheiro, id_pedido), fetch=False, commit=True,
    )


def remover_atribuicao(id_cozinheiro, id_pedido):
    run_query(
        "DELETE FROM PREPARA WHERE idCozinheiro=%s AND idPedido=%s;",
        (id_cozinheiro, id_pedido), fetch=False, commit=True,
    )


# =========================================================
# PROCEDURE sp_finalizar_pedido
# =========================================================
def finalizar_pedido(id_pedido, forma_pagamento):
    return call_procedure(
        "CALL sp_finalizar_pedido(%s, %s, NULL, NULL);",
        (id_pedido, forma_pagamento),
    )


# =========================================================
# FUNCTIONS de consulta/relatório
# =========================================================
def total_pedido(id_pedido):
    return run_query(
        "SELECT fn_calcular_total_pedido(%s) AS total;",
        (id_pedido,),
    )


def faturamento_periodo(data_inicio, data_fim):
    return run_query(
        "SELECT * FROM fn_faturamento_periodo(%s, %s);",
        (data_inicio, data_fim),
    )


def itens_mais_vendidos(limite=5):
    return run_query(
        "SELECT * FROM fn_itens_mais_vendidos(%s);",
        (limite,),
    )
