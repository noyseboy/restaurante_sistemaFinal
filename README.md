# Sistema de Gerenciamento de Restaurante

Aplicação em Python (CLI) conectada ao PostgreSQL, com CRUD completo e uso de
**Function**, **Procedure** e **Trigger** — requisitos do trabalho de Banco de
Dados II (2026.2).

## Instalação

```bash
python -m venv venv
venv\Scripts\activate          # Windows
pip install -r requirements.txt
```

Configure o arquivo `.env` (copie de `.env.example`):

```
DB_HOST=localhost
DB_PORT=5432
DB_NAME=restaurante
DB_USER=postgres
DB_PASSWORD=sua_senha
```

## Criação da base de dados

Crie o banco e execute o script completo (tabelas + functions + procedure +
triggers + dados de exemplo):

```bash
createdb -U postgres restaurante
psql -U postgres -d restaurante -f script.sql
```

Também é possível executar os scripts na ordem modular:

```bash
psql -U postgres -d restaurante -f sql/schema.sql
psql -U postgres -d restaurante -f sql/procedures.sql
psql -U postgres -d restaurante -f sql/seed.sql      # opcional
```

## Execução

```bash
python main.py
```

## Funcionalidades do menu

| Módulo | O que faz |
|---|---|
| Clientes | cadastrar, editar, remover, listar |
| Garçons | cadastrar, remover, listar |
| Cozinheiros | cadastrar, remover, listar |
| Cardápio | cadastrar, remover, listar itens |
| Mesas | cadastrar, remover, listar (com o garçom responsável) |
| Pedidos | criar pedido, adicionar itens, atualizar status, atribuir cozinheiro, remover |
| Contas | emitir conta a partir de um pedido (relação 1:1), marcar como paga |
| Relação Prepara | visualiza a tabela associativa N:M entre cozinheiros e pedidos |
| **Finalizar venda (Procedure)** | executa `sp_finalizar_pedido`: valida, calcula total, emite conta, libera a mesa — com COMMIT/ROLLBACK |
| **Relatórios (Functions)** | faturamento por período, itens mais vendidos e total de um pedido |

## Objetos programáveis no PostgreSQL

| Objeto | Nome | Onde está |
|---|---|---|
| Function escalar | `fn_calcular_total_pedido(idPedido)` | `sql/procedures.sql` |
| Function (tabela) | `fn_faturamento_periodo(data_inicio, data_fim)` | `sql/procedures.sql` |
| Function (tabela) | `fn_itens_mais_vendidos(limite)` | `sql/procedures.sql` |
| Procedure | `sp_finalizar_pedido(idPedido, formaPagamento, OUT idConta, OUT mensagem)` | `sql/procedures.sql` |
| Trigger | `trg_atualiza_total_pedido` (INSERT/UPDATE/DELETE em `ITEM_PEDIDO`) | `sql/procedures.sql` |
| Trigger | `trg_status_mesa` (INSERT/UPDATE em `PEDIDO`) | `sql/procedures.sql` |

### O que a procedure faz

**Etapa 1 – validações** (qualquer falha → `ROLLBACK` + mensagem de erro):
pedido existe, não está cancelado, ainda não possui conta (1:1), possui itens,
todos os itens estão disponíveis e a forma de pagamento foi informada.

**Etapa 2 – escrita com tratamento de exceção:** calcula o total com a function
`fn_calcular_total_pedido`, atualiza o pedido, emite a conta como paga e libera a
mesa. Se algum passo falhar — ou se o total for R$ 0,00 — tudo o que já foi
alterado é **desfeito (ROLLBACK)**.

**Etapa 3 – sucesso:** executa **COMMIT** e devolve a mensagem com o ID da conta.

### O que os triggers fazem

- `trg_atualiza_total_pedido`: mantém `PEDIDO.valorTotal` sincronizado sempre que
  um item é inserido, alterado ou removido de `ITEM_PEDIDO`.
- `trg_status_mesa`: marca a mesa como `Ocupada` ao criar um pedido e como
  `Livre` quando o pedido é entregue ou cancelado.

## Roteiro do seminário

O roteiro completo de apresentação (divisão de tempo, falas, demonstração passo a
passo e perguntas prováveis) está em [`ROTEIRO_APRESENTACAO.md`](ROTEIRO_APRESENTACAO.md).
