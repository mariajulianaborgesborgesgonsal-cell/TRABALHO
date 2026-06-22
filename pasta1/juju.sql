CREATE TABLE jogador (
    id SERIAL PRIMARY KEY,
    nome VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    data_cadastro DATE DEFAULT CURRENT_DATE
);

CREATE TABLE jogo (
    id SERIAL PRIMARY KEY,
    titulo VARCHAR(200) NOT NULL,
    genero VARCHAR(50),
    descricao TEXT
);

CREATE TABLE partida (
    id SERIAL PRIMARY KEY,
    id_jogo INTEGER NOT NULL REFERENCES jogo(id),
    id_jogador1 INTEGER NOT NULL REFERENCES jogador(id),
    id_jogador2 INTEGER NOT NULL REFERENCES jogador(id),
    data_hora TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    pontuacao1 INTEGER DEFAULT 0,
    pontuacao2 INTEGER DEFAULT 0,
    vencedor INTEGER REFERENCES jogador(id)
);

CREATE TABLE ranking (
    id SERIAL PRIMARY KEY,
    id_jogador INTEGER NOT NULL REFERENCES jogador(id),
    id_jogo INTEGER NOT NULL REFERENCES jogo(id),
    pontuacao_total INTEGER DEFAULT 0,
    partidas_jogadas INTEGER DEFAULT 0,
    vitorias INTEGER DEFAULT 0,
    derrotas INTEGER DEFAULT 0,
    empates INTEGER DEFAULT 0,
    posicao_ranking INTEGER,
    UNIQUE (id_jogador, id_jogo)
);

CREATE TABLE conquista (
    id SERIAL PRIMARY KEY,
    id_jogo INTEGER NOT NULL REFERENCES jogo(id),
    nome VARCHAR(100) NOT NULL,
    descricao TEXT,
    condicao TEXT
);

CREATE TABLE conquista_jogador (
    id_jogador INTEGER NOT NULL REFERENCES jogador(id),
    id_conquista INTEGER NOT NULL REFERENCES conquista(id),
    data_obtencao DATE DEFAULT CURRENT_DATE,
    PRIMARY KEY (id_jogador, id_conquista)
);

CREATE TABLE log_partida (
    id SERIAL PRIMARY KEY,
    id_partida INTEGER REFERENCES partida(id),
    acao VARCHAR(50),
    data_hora TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE FUNCTION obter_ranking_jogo(p_id_jogo INTEGER)
RETURNS TABLE(posicao BIGINT, nome_jogador VARCHAR, pontuacao_total INTEGER) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ROW_NUMBER() OVER (ORDER BY r.pontuacao_total DESC) AS posicao,
        j.nome AS nome_jogador,
        r.pontuacao_total
    FROM ranking r
    INNER JOIN jogador j ON r.id_jogador = j.id
    WHERE r.id_jogo = p_id_jogo
    ORDER BY r.pontuacao_total DESC;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE PROCEDURE registrar_partida(
    p_id_jogo INTEGER,
    p_id_jogador1 INTEGER,
    p_id_jogador2 INTEGER,
    p_pontuacao1 INTEGER,
    p_pontuacao2 INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_vencedor INTEGER;
    v_partida_id INTEGER;
    v_conquista RECORD;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM jogador WHERE id = p_id_jogador1) THEN
        RAISE EXCEPTION 'Jogador 1 não encontrado.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM jogador WHERE id = p_id_jogador2) THEN
        RAISE EXCEPTION 'Jogador 2 não encontrado.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM jogo WHERE id = p_id_jogo) THEN
        RAISE EXCEPTION 'Jogo não encontrado.';
    END IF;

    IF p_pontuacao1 > p_pontuacao2 THEN
        v_vencedor := p_id_jogador1;
    ELSIF p_pontuacao2 > p_pontuacao1 THEN
        v_vencedor := p_id_jogador2;
    ELSE
        v_vencedor := NULL;
    END IF;

    INSERT INTO partida (id_jogo, id_jogador1, id_jogador2, pontuacao1, pontuacao2, vencedor)
    VALUES (p_id_jogo, p_id_jogador1, p_id_jogador2, p_pontuacao1, p_pontuacao2, v_vencedor)
    RETURNING id INTO v_partida_id;

    INSERT INTO ranking (id_jogador, id_jogo, pontuacao_total, partidas_jogadas, vitorias, derrotas, empates)
    VALUES (p_id_jogador1, p_id_jogo, p_pontuacao1, 1, 
            CASE WHEN v_vencedor = p_id_jogador1 THEN 1 ELSE 0 END,
            CASE WHEN v_vencedor = p_id_jogador2 THEN 1 ELSE 0 END,
            CASE WHEN v_vencedor IS NULL THEN 1 ELSE 0 END)
    ON CONFLICT (id_jogador, id_jogo) DO UPDATE
    SET pontuacao_total = ranking.pontuacao_total + p_pontuacao1,
        partidas_jogadas = ranking.partidas_jogadas + 1,
        vitorias = ranking.vitorias + (CASE WHEN v_vencedor = p_id_jogador1 THEN 1 ELSE 0 END),
        derrotas = ranking.derrotas + (CASE WHEN v_vencedor = p_id_jogador2 THEN 1 ELSE 0 END),
        empates = ranking.empates + (CASE WHEN v_vencedor IS NULL THEN 1 ELSE 0 END);

    INSERT INTO ranking (id_jogador, id_jogo, pontuacao_total, partidas_jogadas, vitorias, derrotas, empates)
    VALUES (p_id_jogador2, p_id_jogo, p_pontuacao2, 1,
            CASE WHEN v_vencedor = p_id_jogador2 THEN 1 ELSE 0 END,
            CASE WHEN v_vencedor = p_id_jogador1 THEN 1 ELSE 0 END,
            CASE WHEN v_vencedor IS NULL THEN 1 ELSE 0 END)
    ON CONFLICT (id_jogador, id_jogo) DO UPDATE
    SET pontuacao_total = ranking.pontuacao_total + p_pontuacao2,
        partidas_jogadas = ranking.partidas_jogadas + 1,
        vitorias = ranking.vitorias + (CASE WHEN v_vencedor = p_id_jogador2 THEN 1 ELSE 0 END),
        derrotas = ranking.derrotas + (CASE WHEN v_vencedor = p_id_jogador1 THEN 1 ELSE 0 END),
        empates = ranking.empates + (CASE WHEN v_vencedor IS NULL THEN 1 ELSE 0 END);

    FOR v_conquista IN 
        SELECT c.id, c.condicao 
        FROM conquista c 
        WHERE c.id_jogo = p_id_jogo
    LOOP
        IF v_conquista.condicao LIKE 'vitorias >= %' THEN
            DECLARE
                v_limite INTEGER := CAST(substring(v_conquista.condicao FROM 'vitorias >= ([0-9]+)') AS INTEGER);
                v_vitorias_jogador INTEGER;
            BEGIN
                SELECT vitorias INTO v_vitorias_jogador 
                FROM ranking 
                WHERE id_jogador = p_id_jogador1 AND id_jogo = p_id_jogo;
                IF v_vitorias_jogador >= v_limite THEN
                    INSERT INTO conquista_jogador (id_jogador, id_conquista)
                    VALUES (p_id_jogador1, v_conquista.id)
                    ON CONFLICT DO NOTHING;
                END IF;

                SELECT vitorias INTO v_vitorias_jogador 
                FROM ranking 
                WHERE id_jogador = p_id_jogador2 AND id_jogo = p_id_jogo;
                IF v_vitorias_jogador >= v_limite THEN
                    INSERT INTO conquista_jogador (id_jogador, id_conquista)
                    VALUES (p_id_jogador2, v_conquista.id)
                    ON CONFLICT DO NOTHING;
                END IF;
            END;
        END IF;
    END LOOP;

    UPDATE ranking r SET posicao_ranking = subquery.pos
    FROM (
        SELECT id, ROW_NUMBER() OVER (PARTITION BY id_jogo ORDER BY pontuacao_total DESC) AS pos
        FROM ranking
        WHERE id_jogo = p_id_jogo
    ) subquery
    WHERE r.id = subquery.id AND r.id_jogo = p_id_jogo;

    RAISE NOTICE 'Partida registrada com sucesso, ID: %', v_partida_id;
END;
$$;

CREATE OR REPLACE FUNCTION log_partida_trigger()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO log_partida (id_partida, acao)
    VALUES (NEW.id, 'PARTIDA_INSERIDA');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_log_partida
AFTER INSERT ON partida
FOR EACH ROW
EXECUTE FUNCTION log_partida_trigger();

INSERT INTO jogador (nome, email) VALUES
('Carlos Silva', 'carlos@email.com'),
('Mariana Oliveira', 'mariana@email.com'),
('João Pereira', 'joao@email.com');

INSERT INTO jogo (titulo, genero, descricao) VALUES
('Xadrez Online', 'Estratégia', 'Jogo de xadrez multiplayer'),
('Corrida Radical', 'Esporte', 'Jogo de corrida de kart');

INSERT INTO conquista (id_jogo, nome, descricao, condicao) VALUES
(1, 'Mestre do Xadrez', 'Vencer 1 partida de xadrez', 'vitorias >= 1'),
(1, 'Grande Mestre', 'Vencer 5 partidas de xadrez', 'vitorias >= 5');