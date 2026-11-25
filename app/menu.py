"""
Interface de linha de comando (CLI) do Sistema de Gerenciamento de Restaurante.
Feita com a biblioteca `rich` para ficar apresentável em demonstrações.
"""
from rich.console import Console
from rich.table import Table
from rich.panel import Panel
from rich.prompt import Prompt, IntPrompt, FloatPrompt, Confirm
from psycopg2 import Error as PgError
from datetime import date, datetime

from app import repository as repo

console = Console()


# -------------------------------------------------------------------
# Helpers de exibição
# -------------------------------------------------------------------
def formatar_data(valor):
    """Exibe datas no padrão brasileiro dia/mês/ano."""
    if isinstance(valor, (date, datetime)):
        return valor.strftime("%d/%m/%Y")
    if isinstance(valor, str):
        try:
            return datetime.strptime(valor[:10], "%Y-%m-%d").strftime("%d/%m/%Y")
        except ValueError:
            pass
    return str(valor) if valor is not None else "-"


def converter_data_brasileira(valor):
    """Converte DD/MM/AAAA para AAAA-MM-DD antes de enviar ao PostgreSQL."""
    return datetime.strptime(valor, "%d/%m/%Y").strftime("%Y-%m-%d")


def mostrar_tabela(titulo, linhas):
    if not linhas:
        console.print(f"[yellow]Nenhum registro encontrado em {titulo}.[/yellow]")
        return

    tabela = Table(title=titulo, header_style="bold white on dark_red", border_style="grey50")
    for coluna in linhas[0].keys():
        tabela.add_column(str(coluna))
    for linha in linhas:
        valores = [
            formatar_data(v) if "data" in str(coluna).lower() else
            (str(v) if v is not None else "-")
            for coluna, v in linha.items()
        ]
        tabela.add_row(*valores)
    console.print(tabela)


def pausar():
    console.input("\n[grey62]Pressione ENTER para continuar...[/grey62]")


MENSAGENS_ERRO = {
    "23503": "Operação bloqueada: o registro está relacionado a outros dados "
             "(ex.: item já usado em um pedido) ou o ID informado não existe.",
    "23505": "Já existe um registro com esse valor único (ex.: CPF, número da mesa ou pedido com conta).",
    "23502": "Um campo obrigatório não foi preenchido.",
    "23514": "Valor inválido (ex.: preço negativo, quantidade ou capacidade menor que 1).",
    "22001": "Texto longo demais para o campo.",
    "22P02": "Formato de valor inválido.",
}


def executar_seguro(funcao):
    """Executa um submenu sem deixar um erro do banco derrubar a aplicação."""
    try:
        funcao()
    except PgError as exc:
        msg = MENSAGENS_ERRO.get(exc.pgcode, "Erro no banco de dados.")
        console.print(f"\n[bold red]{msg}[/bold red]")
        detalhe = (exc.pgerror or str(exc)).strip().splitlines()[0]
        console.print(f"[grey62]Detalhe técnico: {detalhe}[/grey62]")
        pausar()
    except (KeyboardInterrupt, EOFError):
        console.print("\n[yellow]Operação interrompida.[/yellow]")


def cabecalho(titulo):
    console.clear()
    console.print(Panel.fit(f"[bold white]{titulo}[/bold white]", style="on dark_red"))


# -------------------------------------------------------------------
# Submenus
# -------------------------------------------------------------------
def menu_clientes():
    while True:
        cabecalho("CLIENTES")
        mostrar_tabela("Clientes cadastrados", repo.listar_clientes())
        console.print(
            "\n[bold]1[/bold] Novo cliente   [bold]2[/bold] Editar   "
            "[bold]3[/bold] Remover   [bold]0[/bold] Voltar"
        )
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2", "3"], default="0")

        if opcao == "1":
            nome = Prompt.ask("Nome")
            telefone = Prompt.ask("Telefone", default="")
            email = Prompt.ask("Email", default="")
            repo.criar_cliente(nome, telefone, email)
            console.print("[green]Cliente cadastrado![/green]")
        elif opcao == "2":
            id_cliente = IntPrompt.ask("ID do cliente")
            nome = Prompt.ask("Novo nome")
            telefone = Prompt.ask("Novo telefone", default="")
            email = Prompt.ask("Novo email", default="")
            repo.atualizar_cliente(id_cliente, nome, telefone, email)
            console.print("[green]Cliente atualizado![/green]")
        elif opcao == "3":
            id_cliente = IntPrompt.ask("ID do cliente a remover")
            if Confirm.ask("Confirma remoção?"):
                repo.deletar_cliente(id_cliente)
                console.print("[green]Cliente removido![/green]")
        else:
            return
        pausar()


def menu_garcons():
    while True:
        cabecalho("GARÇONS")
        mostrar_tabela("Garçons cadastrados", repo.listar_garcons())
        console.print("\n[bold]1[/bold] Novo garçom   [bold]2[/bold] Remover   [bold]0[/bold] Voltar")
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2"], default="0")

        if opcao == "1":
            nome = Prompt.ask("Nome")
            cpf = Prompt.ask("CPF")
            turno = Prompt.ask("Turno (Manhã/Tarde/Noite)")
            telefone = Prompt.ask("Telefone", default="")
            repo.criar_garcom(nome, cpf, turno, telefone)
            console.print("[green]Garçom cadastrado![/green]")
        elif opcao == "2":
            id_garcom = IntPrompt.ask("ID do garçom a remover")
            if Confirm.ask("Confirma remoção?"):
                repo.deletar_garcom(id_garcom)
                console.print("[green]Garçom removido![/green]")
        else:
            return
        pausar()


def menu_cozinheiros():
    while True:
        cabecalho("COZINHEIROS")
        mostrar_tabela("Cozinheiros cadastrados", repo.listar_cozinheiros())
        console.print("\n[bold]1[/bold] Novo cozinheiro   [bold]2[/bold] Remover   [bold]0[/bold] Voltar")
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2"], default="0")

        if opcao == "1":
            nome = Prompt.ask("Nome")
            cpf = Prompt.ask("CPF")
            especialidade = Prompt.ask("Especialidade")
            turno = Prompt.ask("Turno (Manhã/Tarde/Noite)")
            repo.criar_cozinheiro(nome, cpf, especialidade, turno)
            console.print("[green]Cozinheiro cadastrado![/green]")
        elif opcao == "2":
            id_cozinheiro = IntPrompt.ask("ID do cozinheiro a remover")
            if Confirm.ask("Confirma remoção?"):
                repo.deletar_cozinheiro(id_cozinheiro)
                console.print("[green]Cozinheiro removido![/green]")
        else:
            return
        pausar()


def menu_cardapio():
    while True:
        cabecalho("CARDÁPIO")
        mostrar_tabela("Itens do cardápio", repo.listar_itens_cardapio())
        console.print(
            "\n[bold]1[/bold] Novo item   [bold]2[/bold] Remover   "
            "[bold]3[/bold] Alterar disponibilidade   [bold]0[/bold] Voltar"
        )
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2", "3"], default="0")

        if opcao == "1":
            nome = Prompt.ask("Nome do item")
            descricao = Prompt.ask("Descrição", default="")
            preco = FloatPrompt.ask("Preço")
            categoria = Prompt.ask("Categoria (Entrada/Prato Principal/Bebida/Sobremesa)")
            repo.criar_item_cardapio(nome, descricao, preco, categoria)
            console.print("[green]Item cadastrado![/green]")
        elif opcao == "2":
            id_item = IntPrompt.ask("ID do item a remover")
            if Confirm.ask("Confirma remoção?"):
                repo.deletar_item_cardapio(id_item)
                console.print("[green]Item removido![/green]")
        elif opcao == "3":
            id_item = IntPrompt.ask("ID do item")
            disponivel = Confirm.ask("Disponível no cardápio?", default=True)
            repo.atualizar_disponibilidade_item(id_item, disponivel)
            console.print("[green]Disponibilidade atualizada![/green]")
        else:
            return
        pausar()


def menu_mesas():
    while True:
        cabecalho("MESAS")
        mostrar_tabela("Mesas", repo.listar_mesas())
        console.print("\n[bold]1[/bold] Nova mesa   [bold]2[/bold] Remover   [bold]0[/bold] Voltar")
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2"], default="0")

        if opcao == "1":
            numero = IntPrompt.ask("Número da mesa")
            capacidade = IntPrompt.ask("Capacidade")
            status = Prompt.ask("Status (Livre/Ocupada/Reservada)", default="Livre")
            localizacao = Prompt.ask("Localização", default="")
            id_garcom = IntPrompt.ask("ID do garçom responsável (0 = nenhum)", default=0)
            repo.criar_mesa(numero, capacidade, status, localizacao, id_garcom or None)
            console.print("[green]Mesa cadastrada![/green]")
        elif opcao == "2":
            id_mesa = IntPrompt.ask("ID da mesa a remover")
            if Confirm.ask("Confirma remoção?"):
                repo.deletar_mesa(id_mesa)
                console.print("[green]Mesa removida![/green]")
        else:
            return
        pausar()


def menu_pedidos():
    while True:
        cabecalho("PEDIDOS")
        mostrar_tabela("Pedidos", repo.listar_pedidos())
        console.print(
            "\n[bold]1[/bold] Novo pedido   [bold]2[/bold] Adicionar item ao pedido   "
            "[bold]3[/bold] Ver itens de um pedido   [bold]4[/bold] Atualizar status   "
            "[bold]5[/bold] Atribuir cozinheiro   [bold]6[/bold] Remover pedido   [bold]0[/bold] Voltar"
        )
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2", "3", "4", "5", "6"], default="0")

        if opcao == "1":
            mostrar_tabela("Clientes", repo.listar_clientes())
            id_cliente = IntPrompt.ask("ID do cliente")
            mostrar_tabela("Mesas", repo.listar_mesas())
            id_mesa = IntPrompt.ask("ID da mesa")
            obs = Prompt.ask("Observações", default="")
            repo.criar_pedido(id_cliente, id_mesa, obs)
            console.print("[green]Pedido criado![/green]")
        elif opcao == "2":
            id_pedido = IntPrompt.ask("ID do pedido")
            mostrar_tabela("Cardápio", repo.listar_itens_cardapio())
            id_item = IntPrompt.ask("ID do item")
            quantidade = IntPrompt.ask("Quantidade", default=1)
            obs = Prompt.ask("Observação", default="")
            repo.adicionar_item_pedido(id_pedido, id_item, quantidade, obs)
            console.print("[green]Item adicionado ao pedido! (Trigger recalculou o valor total.)[/green]")
        elif opcao == "3":
            id_pedido = IntPrompt.ask("ID do pedido")
            mostrar_tabela(f"Itens do pedido {id_pedido}", repo.listar_itens_pedido(id_pedido))
        elif opcao == "4":
            id_pedido = IntPrompt.ask("ID do pedido")
            status = Prompt.ask("Novo status (Em preparo/Pronto/Entregue/Cancelado)")
            repo.atualizar_status_pedido(id_pedido, status)
            console.print("[green]Status atualizado![/green]")
        elif opcao == "5":
            mostrar_tabela("Cozinheiros", repo.listar_cozinheiros())
            id_cozinheiro = IntPrompt.ask("ID do cozinheiro")
            id_pedido = IntPrompt.ask("ID do pedido")
            repo.atribuir_cozinheiro(id_cozinheiro, id_pedido)
            console.print("[green]Cozinheiro atribuído ao pedido (relação N:M - PREPARA)![/green]")
        elif opcao == "6":
            id_pedido = IntPrompt.ask("ID do pedido a remover")
            if Confirm.ask("Confirma remoção?"):
                repo.deletar_pedido(id_pedido)
                console.print("[green]Pedido removido![/green]")
        else:
            return
        pausar()


def menu_contas():
    while True:
        cabecalho("CONTAS")
        mostrar_tabela("Contas emitidas", repo.listar_contas())
        console.print(
            "\n[bold]1[/bold] Emitir conta   [bold]2[/bold] Marcar como paga   [bold]0[/bold] Voltar"
        )
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2"], default="0")

        if opcao == "1":
            mostrar_tabela("Pedidos", repo.listar_pedidos())
            id_pedido = IntPrompt.ask("ID do pedido")
            forma = Prompt.ask("Forma de pagamento (Dinheiro/Cartão de crédito/Cartão de débito/Pix)")
            repo.emitir_conta(id_pedido, forma)
            console.print("[green]Conta emitida! (relação 1:1 com PEDIDO)[/green]")
        elif opcao == "2":
            id_conta = IntPrompt.ask("ID da conta")
            repo.pagar_conta(id_conta)
            console.print("[green]Conta marcada como paga![/green]")
        else:
            return
        pausar()


def menu_preparo():
    cabecalho("RELAÇÃO PREPARA (N:M — Cozinheiro x Pedido)")
    mostrar_tabela("Atribuições de preparo", repo.listar_prepara())
    pausar()


def menu_finalizar_venda():
    cabecalho("FINALIZAR VENDA (PROCEDURE sp_finalizar_pedido)")
    mostrar_tabela("Pedidos", repo.listar_pedidos())

    id_pedido = IntPrompt.ask("ID do pedido a finalizar")
    mostrar_tabela(f"Itens do pedido {id_pedido}", repo.listar_itens_pedido(id_pedido))
    forma = Prompt.ask(
        "Forma de pagamento (Dinheiro/Cartão de crédito/Cartão de débito/Pix)"
    )

    try:
        resultado = repo.finalizar_pedido(id_pedido, forma)
    except Exception as exc:
        console.print(f"[bold red]Erro ao executar a procedure: {exc}[/bold red]")
        pausar()
        return

    if not resultado:
        console.print("[bold red]A procedure não retornou resultado.[/bold red]")
        pausar()
        return

    mensagem = resultado["p_mensagem"]
    if mensagem.startswith("OK"):
        console.print(f"[bold green]{mensagem}[/bold green]")
    else:
        console.print(f"[bold red]{mensagem}[/bold red]")
        console.print("[yellow]A transação foi desfeita com ROLLBACK.[/yellow]")

    pausar()


def menu_relatorios():
    while True:
        cabecalho("RELATÓRIOS (FUNCTIONS)")
        console.print(
            "\n[bold]1[/bold] Faturamento por período\n"
            "[bold]2[/bold] Itens mais vendidos\n"
            "[bold]3[/bold] Total atual de um pedido\n"
            "[bold]0[/bold] Voltar"
        )
        opcao = Prompt.ask("Escolha", choices=["0", "1", "2", "3"], default="0")

        if opcao == "1":
            inicio = Prompt.ask("Data inicial (DD/MM/AAAA)")
            fim = Prompt.ask("Data final (DD/MM/AAAA)")
            try:
                inicio_db = converter_data_brasileira(inicio)
                fim_db = converter_data_brasileira(fim)
            except ValueError:
                console.print("[bold red]Formato inválido. Use DD/MM/AAAA.[/bold red]")
                pausar()
                continue
            mostrar_tabela(
                f"Faturamento de {inicio} a {fim}",
                repo.faturamento_periodo(inicio_db, fim_db),
            )
        elif opcao == "2":
            limite = IntPrompt.ask("Quantidade de itens", default=5)
            mostrar_tabela("Itens mais vendidos", repo.itens_mais_vendidos(limite))
        elif opcao == "3":
            id_pedido = IntPrompt.ask("ID do pedido")
            mostrar_tabela(f"Total do pedido {id_pedido}", repo.total_pedido(id_pedido))
        else:
            return
        pausar()


# -------------------------------------------------------------------
# Menu principal
# -------------------------------------------------------------------
def menu_principal():
    while True:
        cabecalho("SISTEMA DE GERENCIAMENTO DE RESTAURANTE")
        console.print(
            "[bold]1[/bold] Clientes\n"
            "[bold]2[/bold] Garçons\n"
            "[bold]3[/bold] Cozinheiros\n"
            "[bold]4[/bold] Cardápio\n"
            "[bold]5[/bold] Mesas\n"
            "[bold]6[/bold] Pedidos\n"
            "[bold]7[/bold] Contas\n"
            "[bold]8[/bold] Relação Prepara (N:M)\n"
            "[bold]9[/bold] Finalizar venda (Procedure)\n"
            "[bold]10[/bold] Relatórios (Functions)\n"
            "[bold]0[/bold] Sair"
        )
        opcao = Prompt.ask("\nEscolha uma opção", choices=[str(n) for n in range(11)], default="0")

        if opcao == "1":
            executar_seguro(menu_clientes)
        elif opcao == "2":
            executar_seguro(menu_garcons)
        elif opcao == "3":
            executar_seguro(menu_cozinheiros)
        elif opcao == "4":
            executar_seguro(menu_cardapio)
        elif opcao == "5":
            executar_seguro(menu_mesas)
        elif opcao == "6":
            executar_seguro(menu_pedidos)
        elif opcao == "7":
            executar_seguro(menu_contas)
        elif opcao == "8":
            executar_seguro(menu_preparo)
        elif opcao == "9":
            executar_seguro(menu_finalizar_venda)
        elif opcao == "10":
            executar_seguro(menu_relatorios)
        else:
            console.print("\n[bold dark_red]Encerrando o sistema. Até logo![/bold dark_red]")
            break
