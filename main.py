"""
Sistema de Gerenciamento de Restaurante
Ponto de entrada da aplicação (CLI em Python + PostgreSQL).

Como usar:
    1. Configure o arquivo .env (copie de .env.example)
    2. Crie as tabelas: psql -U <usuario> -d <banco> -f sql/schema.sql
    3. (Opcional) Popule com dados de exemplo: psql -U <usuario> -d <banco> -f sql/seed.sql
    4. Rode este arquivo: python main.py
"""
from app.menu import menu_principal

if __name__ == "__main__":
    menu_principal()
