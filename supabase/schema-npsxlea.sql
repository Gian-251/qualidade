-- ============================================================
-- Schema NPS x LEA — Monitoria de Detratores
-- Tabelas: npslea_config (colunas), npslea_casos (dados), npslea_presence (online)
-- ============================================================

-- 1) Configuração de colunas (uma única linha com id 'cols')
CREATE TABLE IF NOT EXISTS npslea_config (
    id TEXT PRIMARY KEY,
    cols JSONB NOT NULL DEFAULT '[]'::jsonb,
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- 2) Casos (linhas da planilha). `d` guarda todos os campos dinamicamente.
CREATE TABLE IF NOT EXISTS npslea_casos (
    id TEXT PRIMARY KEY,
    n INTEGER NOT NULL DEFAULT 0,
    d JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- 3) Presença (quem está online e em qual caso)
CREATE TABLE IF NOT EXISTS npslea_presence (
    user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    nome TEXT NOT NULL DEFAULT '',
    avatar_url TEXT,
    caso_id TEXT,
    last_seen TIMESTAMPTZ DEFAULT now()
);

-- Migração: garante a coluna de avatar caso a tabela já exista
ALTER TABLE npslea_presence ADD COLUMN IF NOT EXISTS avatar_url TEXT;

-- Índices
CREATE INDEX IF NOT EXISTS idx_npslea_casos_n ON npslea_casos(n);
CREATE INDEX IF NOT EXISTS idx_npslea_presence_last_seen ON npslea_presence(last_seen);

-- ============================================================
-- Row Level Security
-- ============================================================
ALTER TABLE npslea_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE npslea_casos ENABLE ROW LEVEL SECURITY;
ALTER TABLE npslea_presence ENABLE ROW LEVEL SECURITY;

-- Cargo do usuário autenticado (busca na tabela perfis).
-- SECURITY DEFINER evita depender das políticas de SELECT da própria perfis.
CREATE OR REPLACE FUNCTION public.perfil_cargo() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT cargo FROM perfis WHERE perfis.id = auth.uid() $$;

-- Privilégios para usuários autenticados.
-- DELETE direto via REST só é concedido a quem pode gerenciar a base
-- (analista/supervisor/admin). O botão "Excluir toda a base" no NPSxLEA.html
-- é exclusivo do cargo admin, mas o banco já restringe o resto.
GRANT SELECT, INSERT, UPDATE, DELETE ON public.npslea_config TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.npslea_casos TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.npslea_presence TO authenticated;

-- Config e casos: leitura/escrita pela equipe autenticada.
-- Exclusão de linhas (casos/config) restrita a analista/supervisor/admin;
-- monitores não apagam nada no banco.
DROP POLICY IF EXISTS "npslea_config_autenticado" ON npslea_config;
CREATE POLICY "npslea_config_autenticado" ON npslea_config
    FOR SELECT TO authenticated USING (auth.role() = 'authenticated');
DROP POLICY IF EXISTS "npslea_config_ins_autenticado" ON npslea_config;
CREATE POLICY "npslea_config_ins_autenticado" ON npslea_config
    FOR INSERT TO authenticated WITH CHECK (auth.role() = 'authenticated');
DROP POLICY IF EXISTS "npslea_config_upd_autenticado" ON npslea_config;
CREATE POLICY "npslea_config_upd_autenticado" ON npslea_config
    FOR UPDATE TO authenticated USING (auth.role() = 'authenticated') WITH CHECK (auth.role() = 'authenticated');
DROP POLICY IF EXISTS "npslea_config_gestores_del" ON npslea_config;
CREATE POLICY "npslea_config_gestores_del" ON npslea_config
    FOR DELETE TO authenticated USING (public.perfil_cargo() IN ('analista','supervisor','admin'));

DROP POLICY IF EXISTS "npslea_casos_autenticado" ON npslea_casos;
CREATE POLICY "npslea_casos_autenticado" ON npslea_casos
    FOR SELECT TO authenticated USING (auth.role() = 'authenticated');
DROP POLICY IF EXISTS "npslea_casos_ins_autenticado" ON npslea_casos;
CREATE POLICY "npslea_casos_ins_autenticado" ON npslea_casos
    FOR INSERT TO authenticated WITH CHECK (auth.role() = 'authenticated');
DROP POLICY IF EXISTS "npslea_casos_upd_autenticado" ON npslea_casos;
CREATE POLICY "npslea_casos_upd_autenticado" ON npslea_casos
    FOR UPDATE TO authenticated USING (auth.role() = 'authenticated') WITH CHECK (auth.role() = 'authenticated');
DROP POLICY IF EXISTS "npslea_casos_gestores_del" ON npslea_casos;
CREATE POLICY "npslea_casos_gestores_del" ON npslea_casos
    FOR DELETE TO authenticated USING (public.perfil_cargo() IN ('analista','supervisor','admin'));

-- Presença: todos autenticados LEEM; cada um grava apenas a própria linha
DROP POLICY IF EXISTS "npslea_presence_sel" ON npslea_presence;
CREATE POLICY "npslea_presence_sel" ON npslea_presence
    FOR SELECT USING (auth.role() = 'authenticated');

DROP POLICY IF EXISTS "npslea_presence_ins" ON npslea_presence;
CREATE POLICY "npslea_presence_ins" ON npslea_presence
    FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "npslea_presence_upd" ON npslea_presence;
CREATE POLICY "npslea_presence_upd" ON npslea_presence
    FOR UPDATE USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "npslea_presence_del" ON npslea_presence;
CREATE POLICY "npslea_presence_del" ON npslea_presence
    FOR DELETE USING (auth.uid() = user_id);

-- ============================================================
-- Exclusão TOTAL da base: RPC exclusiva do cargo admin.
-- O botão "Excluir toda a base" (NPSxLEA.html) chama apenas esta função.
-- ============================================================
CREATE OR REPLACE FUNCTION public.npslea_excluir_base_admin()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    apagados integer;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM perfis WHERE perfis.id = auth.uid() AND perfis.cargo = 'admin'
    ) THEN
        RAISE EXCEPTION 'Apenas o admin pode excluir toda a base.';
    END IF;

    DELETE FROM npslea_casos;
    GET DIAGNOSTICS apagados = ROW_COUNT;
    RETURN apagados;
END;
$$;

GRANT EXECUTE ON FUNCTION public.npslea_excluir_base_admin() TO authenticated;

-- Config inicial (linha vazia de colunas)
INSERT INTO npslea_config (id, cols) VALUES ('cols', '[]'::jsonb)
ON CONFLICT (id) DO NOTHING;