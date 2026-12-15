-- ============================================================
-- Seed — Analistas NPS x LEA
-- Pré-requisito: os usuários já precisam existir em auth.users
-- (crie em Authentication > Users, ou deixe que façam login pelo Google
--  uma vez, para o auth.users ter a linha com o e-mail).
-- ============================================================

INSERT INTO perfis (id, nome, email, cargo, criado_em)
SELECT u.id, v.nome, v.email, 'analista', now()
FROM (VALUES
    ('carolinapaiva.konecta@outsourcing-account.com',  'Carolina Paiva'),
    ('joaopavani.konecta@outsourcing-account.com',     'João Pavani'),
    ('pedrosilva.konecta@outsourcing-account.com',     'Pedro Silva'),
    ('kathilynwerneck.konecta@outsourcing-account.com','Kathilyn Werneck')
) AS v(email, nome)
JOIN auth.users u ON u.email = v.email
ON CONFLICT (email) DO UPDATE
    SET cargo = 'analista', nome = EXCLUDED.nome;

-- Conferir:
SELECT p.email, p.nome, p.cargo FROM perfis p
WHERE p.email IN (
    'carolinapaiva.konecta@outsourcing-account.com',
    'joaopavani.konecta@outsourcing-account.com',
    'pedrosilva.konecta@outsourcing-account.com',
    'kathilynwerneck.konecta@outsourcing-account.com'
);