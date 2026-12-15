-- ============================================================
-- SQL EDITOR - Supabase: Tabela qualidade + Perfis
-- Projeto: qualidade | Qualidade
-- Cargos: monitor, analista, supervisor, admin
-- Login restrito a @konecta.com, @latam.com e @outsourcing-account.com
-- (trigger em auth.users + CHECK em perfis; o front do login.html valida igual).
-- Políticas de perfis e exclusão da base npslea ficam em perfis-google.sql /
-- schema-npsxlea.sql; este script é a base idempotente das tabelas.
-- ============================================================

-- 1) Extensão para UUID (geralmente já ativa no Supabase)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 2) Tabela perfis (vinculada ao auth.users)
CREATE TABLE IF NOT EXISTS perfis (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    nome TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    cargo TEXT NOT NULL CHECK (cargo IN ('monitor', 'analista', 'supervisor', 'admin')),
    criado_em TIMESTAMPTZ DEFAULT now()
);

-- 2.0) Domínio permitido: somente @konecta.com, @latam.com e @outsourcing-account.com
-- conseguem se registrar/logar (trigger bloqueia no auth.users) e entrar em perfis.
CREATE OR REPLACE FUNCTION public.bloquear_email_fora_dominio()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE v_email text;
BEGIN
    v_email := lower(coalesce(NEW.email, ''));
    IF v_email <> '' AND v_email !~ '@(konecta\.com|latam\.com|outsourcing-account\.com)$' THEN
        RAISE EXCEPTION 'E-mail institucional obrigatório: use @konecta.com, @latam.com ou @outsourcing-account.com.';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_dominio_email ON auth.users;
CREATE TRIGGER trg_dominio_email
    BEFORE INSERT OR UPDATE OF email ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.bloquear_email_fora_dominio();

ALTER TABLE perfis DROP CONSTRAINT IF EXISTS chk_email_dominio_permitido;
ALTER TABLE perfis ADD CONSTRAINT chk_email_dominio_permitido
    CHECK (lower(email) ~ '@(konecta\.com|latam\.com|outsourcing-account\.com)$');

-- 2.0b) Migração: coluna email em perfis (instalações antigas não a têm).
-- As RPCs de gestão de usuários (perfis-google.sql) gravam/lêem esse campo.
ALTER TABLE perfis ADD COLUMN IF NOT EXISTS email TEXT;

UPDATE perfis p
SET email = lower(u.email)
FROM auth.users u
WHERE p.id = u.id
  AND (p.email IS NULL OR p.email = '');

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_indexes
        WHERE schemaname = 'public' AND indexname = 'idx_perfis_email_unico'
    ) THEN
        CREATE UNIQUE INDEX idx_perfis_email_unico ON perfis(email);
    END IF;
END
$$;

-- 2.1) Migração: inclui o cargo 'analista' (aba Analista / Supervisor no NPSxLEA)
-- Remove o CHECK antigo de cargo (nome gerado automaticamente) e recria permitindo 'analista'.
DO $$
DECLARE
    rec record;
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'chk_perfis_cargo'
          AND conrelid = 'public.perfis'::regclass
    ) THEN
        FOR rec IN
            SELECT conname
            FROM pg_constraint
            WHERE conrelid = 'public.perfis'::regclass
              AND contype = 'c'
              AND pg_get_constraintdef(oid) ILIKE '%cargo%'
        LOOP
            EXECUTE format('ALTER TABLE public.perfis DROP CONSTRAINT %I', rec.conname);
        END LOOP;
        ALTER TABLE public.perfis
            ADD CONSTRAINT chk_perfis_cargo
            CHECK (cargo IN ('monitor', 'analista', 'supervisor', 'admin'));
    END IF;
END
$$;

-- 2.2) RPC exclusiva do admin para excluir TODA a base NPS x LEA.
-- O botão "Excluir toda a base" no NPSxLEA.html só executa por aqui.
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

-- 3) Tabela qualidade (conforme sua URL: /rest/v1/qualidade)
CREATE TABLE IF NOT EXISTS qualidade (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    monitor_id UUID REFERENCES perfis(id) ON DELETE CASCADE NOT NULL,
    atendente_nome TEXT NOT NULL,
    protocolo_atendimento TEXT UNIQUE NOT NULL,
    data_atendimento TIMESTAMPTZ NOT NULL,
    nota_final NUMERIC,
    status_qualidade TEXT NOT NULL CHECK (status_qualidade IN ('Conforme', 'Não Conforme', 'Ponto de Atenção')),
    criterios_avaliados JSONB,
    observacoes TEXT,
    criado_em TIMESTAMPTZ DEFAULT now()
);

-- 4) Row Level Security (RLS) em todas as tabelas
ALTER TABLE perfis ENABLE ROW LEVEL SECURITY;
ALTER TABLE qualidade ENABLE ROW LEVEL SECURITY;

-- Cargo do usuário autenticado (SECURITY DEFINER: as políticas de perfis
-- NÃO podem consultar perfis dentro delas mesmas — evita recursão de RLS).
CREATE OR REPLACE FUNCTION public.perfil_cargo() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT cargo FROM perfis WHERE perfis.id = auth.uid() $$;

-- 5) Políticas RLS de perfis (mesmo conjunto aplicado em perfis-google.sql):
-- própria linha para o usuário comum, tudo para admin via perfil_cargo()
-- (SECURITY DEFINER, sem consultar perfis dentro das políticas).
DROP POLICY IF EXISTS "perfis_sel_proprio" ON perfis;
CREATE POLICY "perfis_sel_proprio" ON perfis
    FOR SELECT TO authenticated USING (auth.uid() = id);
DROP POLICY IF EXISTS "perfis_ins_proprio" ON perfis;
CREATE POLICY "perfis_ins_proprio" ON perfis
    FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
DROP POLICY IF EXISTS "perfis_upd_proprio" ON perfis;
CREATE POLICY "perfis_upd_proprio" ON perfis
    FOR UPDATE TO authenticated USING (auth.uid() = id) WITH CHECK (auth.uid() = id);
DROP POLICY IF EXISTS "perfis_admin_todos" ON perfis;
CREATE POLICY "perfis_admin_todos" ON perfis
    FOR ALL TO authenticated
    USING (public.perfil_cargo() = 'admin')
    WITH CHECK (public.perfil_cargo() = 'admin');
DROP POLICY IF EXISTS "perfis_gestores_select" ON perfis;
CREATE POLICY "perfis_gestores_select" ON perfis
    FOR SELECT TO authenticated USING (cargo IN ('supervisor', 'admin'));

-- qualidade: monitor só acessa suas próprias monitorias
DROP POLICY IF EXISTS "qualidade_monitor_proprio" ON qualidade;
CREATE POLICY "qualidade_monitor_proprio" ON qualidade
FOR ALL
USING ((select auth.uid()) = monitor_id)
WITH CHECK ((select auth.uid()) = monitor_id);

-- qualidade: supervisor e admin veem tudo (opcional, descomente se quiser)
-- CREATE POLICY "qualidade_supervisor_admin_tudo" ON qualidade
-- FOR ALL
-- USING (
--     EXISTS (
--         SELECT 1 FROM perfis
--         WHERE perfis.id = auth.uid()
--         AND perfis.cargo IN ('supervisor', 'admin')
--     )
-- );

-- 6) Índices para performance (ignoram os já existentes)
CREATE INDEX IF NOT EXISTS idx_qualidade_monitor_id ON qualidade(monitor_id);
CREATE INDEX IF NOT EXISTS idx_qualidade_criado_em ON qualidade(criado_em);
CREATE INDEX IF NOT EXISTS idx_qualidade_protocolo ON qualidade(protocolo_atendimento);
CREATE INDEX IF NOT EXISTS idx_perfis_email ON perfis(email);

-- ============================================================
-- COMO USAR:
-- 1. Acesse https://app.supabase.com > seu projeto > SQL Editor
-- 2. Execute este script (base) e depois perfis-google.sql (RPCs/RLS de perfis).
-- 3. O login é pelo Google OAuth; ao entrar, o perfil é criado automaticamente
--    (cargo padrão 'monitor'). O admin promove para analista/supervisor/admin
--    na própria página admin.html.
-- ============================================================

-- Exemplo de inserção de perfil (substitua pelo UUID real do usuário):
-- INSERT INTO perfis (id, nome, email, cargo) VALUES
-- ('00000000-0000-0000-0000-000000000001', 'João Silva', 'joao@konecta.com', 'monitor'),
-- ('00000000-0000-0000-0000-000000000002', 'Maria Souza', 'maria@latam.com', 'supervisor'),
-- ('00000000-0000-0000-0000-000000000003', 'Admin', 'admin@outsourcing-account.com', 'admin');

-- ============================================================
-- AVISO DE SEGURANÇA:
-- Nunca use a sb_secret_... (service_role) no frontend.
-- Use apenas a sb_publishable_... (ANON_KEY) no config.js.
-- ============================================================