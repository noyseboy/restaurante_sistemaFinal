"""
Conexão com o banco de dados PostgreSQL.
As credenciais são lidas do arquivo .env (veja .env.example).
"""
import os
import sys
import psycopg2
import psycopg2.extras
from dotenv import load_dotenv

load_dotenv()

DB_CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": os.getenv("DB_PORT", "5432"),
    "dbname": os.getenv("DB_NAME", "restaurante"),
    "user": os.getenv("DB_USER", "postgres"),
    "password": os.getenv("DB_PASSWORD", ""),
}


def get_connection():
    """Abre e retorna uma nova conexão com o PostgreSQL."""
    try:
        return psycopg2.connect(**DB_CONFIG)
    except psycopg2.OperationalError as exc:
        print("\n[ERRO] Não foi possível conectar ao PostgreSQL.")
        print(f"Detalhes: {exc}")
        print("Verifique se o banco está rodando e se o arquivo .env está correto.\n")
        sys.exit(1)


def run_query(query, params=None, fetch=True, commit=False):
    """
    Executa uma query.
    - fetch=True  -> retorna as linhas (SELECT)
    - commit=True -> confirma a transação (INSERT/UPDATE/DELETE)
    Retorna uma lista de dicionários (RealDictCursor) quando fetch=True.
    """
    conn = get_connection()
    try:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(query, params or ())
            result = cur.fetchall() if fetch else None
            if commit:
                conn.commit()
            return result
    except Exception as exc:
        conn.rollback()
        raise exc
    finally:
        conn.close()


def call_procedure(query, params=None):
    """
    Executa um CALL de procedure.
    Usa autocommit porque a própria procedure controla a transação
    (COMMIT/ROLLBACK internos).
    Retorna a linha com os parâmetros OUT, quando houver.
    """
    conn = get_connection()
    conn.autocommit = True
    try:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(query, params or ())
            try:
                return cur.fetchone()
            except psycopg2.ProgrammingError:
                return None
    finally:
        conn.close()
