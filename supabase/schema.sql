-- Tabela perfis
CREATE TABLE perfis (
    id UUID PRIMARY KEY REFERENCES auth.users(id),
    nome TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE
        CHECK (lower(email) ~ '@(konecta\.com|latam\.com|outsourcing-account\.com)$'),
    cargo TEXT NOT NULL CHECK (cargo IN ('monitor', 'analista', 'supervisor', 'admin')),
    criado_em TIMESTAMPTZ DEFAULT now()
);

-- Tabela monitorias
CREATE TABLE monitorias (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    monitor_id UUID REFERENCES perfis(id) NOT NULL,
    atendente_nome TEXT NOT NULL,
    protocolo_atendimento TEXT UNIQUE NOT NULL,
    data_atendimento TIMESTAMPTZ NOT NULL,
    nota_final NUMERIC,
    status_qualidade TEXT NOT NULL CHECK (status_qualidade IN ('Conforme', 'Não Conforme', 'Ponto de Atenção')),
    criterios_avaliados JSONB,
    observacoes TEXT,
    criado_em TIMESTAMPTZ DEFAULT now()
);

-- Row Level Security (RLS) Obrigatório
ALTER TABLE perfis ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Permitir acesso autenticado em perfis" ON perfis FOR ALL USING (auth.role() = 'authenticated');

ALTER TABLE monitorias ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Permitir acesso autenticado em monitorias" ON monitorias FOR ALL USING (auth.role() = 'authenticated');