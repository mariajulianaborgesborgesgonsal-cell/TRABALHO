import psycopg2
from psycopg2 import sql

DB_NAME = "sistema_jogos"
DB_USER = "postgres"
DB_PASS = "123456"
DB_HOST = "localhost"
DB_PORT = "5432"

def conectar():
    return psycopg2.connect(
        dbname=DB_NAME,
        user=DB_USER,
        password=DB_PASS,
        host=DB_HOST,
        port=DB_PORT
    )

def listar_jogadores():
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT id, nome, email, data_cadastro FROM jogador ORDER BY id")
            jogadores = cur.fetchall()
            print("\n--- JOGADORES ---")
            for j in jogadores:
                print(f"ID: {j[0]}, Nome: {j[1]}, Email: {j[2]}, Cadastro: {j[3]}")

def listar_jogos():
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT id, titulo, genero FROM jogo ORDER BY id")
            jogos = cur.fetchall()
            print("\n--- JOGOS ---")
            for j in jogos:
                print(f"ID: {j[0]}, Título: {j[1]}, Gênero: {j[2]}")

def inserir_jogador():
    nome = input("Nome: ")
    email = input("Email: ")
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO jogador (nome, email) VALUES (%s, %s)",
                (nome, email)
            )
    print("Jogador inserido com sucesso!")

def inserir_jogo():
    titulo = input("Título: ")
    genero = input("Gênero: ")
    descricao = input("Descrição: ")
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "INSERT INTO jogo (titulo, genero, descricao) VALUES (%s, %s, %s)",
                (titulo, genero, descricao)
            )
    print("Jogo inserido com sucesso!")

def atualizar_jogador():
    id_jog = int(input("ID do jogador a atualizar: "))
    novo_email = input("Novo email: ")
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("UPDATE jogador SET email = %s WHERE id = %s", (novo_email, id_jog))
            if cur.rowcount == 0:
                print("Jogador não encontrado.")
            else:
                print("Email atualizado!")

def deletar_jogador():
    id_jog = int(input("ID do jogador a deletar: "))
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("DELETE FROM jogador WHERE id = %s", (id_jog,))
            if cur.rowcount == 0:
                print("Jogador não encontrado.")
            else:
                print("Jogador removido!")

def registrar_partida():
    id_jogo = int(input("ID do jogo: "))
    id_j1 = int(input("ID do jogador 1: "))
    id_j2 = int(input("ID do jogador 2: "))
    p1 = int(input("Pontuação do jogador 1: "))
    p2 = int(input("Pontuação do jogador 2: "))
    try:
        with conectar() as conn:
            with conn.cursor() as cur:
                cur.callproc('registrar_partida', (id_jogo, id_j1, id_j2, p1, p2))
        print("Partida registrada com sucesso!")
    except Exception as e:
        print(f"Erro ao registrar partida: {e}")

def ver_ranking():
    id_jogo = int(input("ID do jogo: "))
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM obter_ranking_jogo(%s)", (id_jogo,))
            ranking = cur.fetchall()
            print(f"\n--- RANKING DO JOGO ID {id_jogo} ---")
            for pos, nome, pts in ranking:
                print(f"Posição: {pos}, Jogador: {nome}, Pontuação Total: {pts}")

def listar_conquistas_jogador():
    id_jog = int(input("ID do jogador: "))
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("""
                SELECT c.nome, c.descricao, cj.data_obtencao
                FROM conquista_jogador cj
                JOIN conquista c ON cj.id_conquista = c.id
                WHERE cj.id_jogador = %s
            """, (id_jog,))
            conquistas = cur.fetchall()
            if conquistas:
                print(f"\n--- CONQUISTAS DO JOGADOR {id_jog} ---")
                for nome, desc, data in conquistas:
                    print(f"Conquista: {nome} - {desc} (obtida em {data})")
            else:
                print("Nenhuma conquista obtida ainda.")

def listar_partidas():
    with conectar() as conn:
        with conn.cursor() as cur:
            cur.execute("""
                SELECT p.id, j.titulo, j1.nome AS jogador1, j2.nome AS jogador2,
                       p.pontuacao1, p.pontuacao2, p.data_hora, 
                       COALESCE(jv.nome, 'Empate') AS vencedor
                FROM partida p
                JOIN jogo j ON p.id_jogo = j.id
                JOIN jogador j1 ON p.id_jogador1 = j1.id
                JOIN jogador j2 ON p.id_jogador2 = j2.id
                LEFT JOIN jogador jv ON p.vencedor = jv.id
                ORDER BY p.data_hora DESC
            """)
            partidas = cur.fetchall()
            print("\n--- PARTIDAS ---")
            for part in partidas:
                print(f"ID: {part[0]}, Jogo: {part[1]}, {part[2]} vs {part[3]}, "
                      f"Placar: {part[4]} x {part[5]}, Vencedor: {part[7]}, Data: {part[6]}")

def menu():
    while True:
        print("\n=== SISTEMA DE PARTIDAS E RANKING ===")
        print("1. Listar jogadores")
        print("2. Listar jogos")
        print("3. Inserir jogador")
        print("4. Inserir jogo")
        print("5. Atualizar email do jogador")
        print("6. Deletar jogador")
        print("7. Registrar partida (Procedure)")
        print("8. Ver ranking de um jogo (Function)")
        print("9. Listar conquistas de um jogador")
        print("10. Listar todas as partidas")
        print("0. Sair")
        opcao = input("Escolha uma opção: ")

        if opcao == "1":
            listar_jogadores()
        elif opcao == "2":
            listar_jogos()
        elif opcao == "3":
            inserir_jogador()
        elif opcao == "4":
            inserir_jogo()
        elif opcao == "5":
            atualizar_jogador()
        elif opcao == "6":
            deletar_jogador()
        elif opcao == "7":
            registrar_partida()
        elif opcao == "8":
            ver_ranking()
        elif opcao == "9":
            listar_conquistas_jogador()
        elif opcao == "10":
            listar_partidas()
        elif opcao == "0":
            break
        else:
            print("Opção inválida.")

if __name__ == "__main__":
    menu()