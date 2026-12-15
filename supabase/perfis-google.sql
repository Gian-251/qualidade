-- ============================================================
-- GESTÃO DE USUÁRIOS (admin.html) — RLS não recursiva + RPCs
-- Execute este script no SQL Editor do Supabase.
-- Resolve: admin vê TODOS os logins (auth.users), mesmo sem perfil ainda.
-- ============================================================

-- ------------------------------------------------------------
-- Somente e-mails institucionais podem se registrar/logar:
-- @konecta.com, @latam.com e @outsourcing-account.com.
-- Barreira no BANCO: trigger em auth.users + CHECK em perfis.
-- ------------------------------------------------------------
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

-- Migração: garante a coluna email em perfis e preenche com o
-- e-mail real de cada login (auth.users). Instalações antigas
-- criaram perfis sem essa coluna e as RPCs abaixo dependem dela.
-- ------------------------------------------------------------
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

-- Cargo do usuário autenticado. SECURITY DEFINER evita recursão de RLS
-- (as políticas de perfis NÃO podem consultar perfis dentro delas mesmas).
CREATE OR REPLACE FUNCTION public.perfil_cargo() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$ SELECT cargo FROM perfis WHERE perfis.id = auth.uid() $$;

-- Lista todos os logins (auth.users) com o cargo do perfil, se houver.
-- Exclusiva do admin. Retorna tem_perfil = false para quem nunca logou/perfil ausente.
CREATE OR REPLACE FUNCTION public.admin_perfis_listar()
RETURNS TABLE (id uuid, nome text, email text, cargo text, criado_em timestamptz, tem_perfil boolean)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
    IF public.perfil_cargo() <> 'admin' THEN
        RAISE EXCEPTION 'Apenas o admin pode listar usuários.';
    END IF;

    -- Casts explícitos: auth.users.email é varchar(255) e u.id é uuid,
    -- sem ::text/::uuid o RETURN QUERY falha com
    -- "structure of query does not match function result type".
    RETURN QUERY
    SELECT u.id::uuid,
           COALESCE(p.nome, NULLIF(TRIM(u.raw_user_meta_data->>'full_name'), ''), split_part(u.email, '@', 1))::text AS nome,
           u.email::text AS email,
           COALESCE(p.cargo, 'monitor')::text AS cargo,
           COALESCE(p.criado_em, u.created_at)::timestamptz AS criado_em,
           (p.id IS NOT NULL)::boolean AS tem_perfil
    FROM auth.users u
    LEFT JOIN perfis p ON p.id = u.id
    ORDER BY 2;
END;
$$;

-- Cria/atualiza o perfil de um login. Exclusiva do admin.
-- p_id opcional: se ausente, localiza o login pelo e-mail.
CREATE OR REPLACE FUNCTION public.admin_perfil_salvar(
    p_id uuid DEFAULT NULL,
    p_email text DEFAULT NULL,
    p_nome text DEFAULT NULL,
    p_cargo text DEFAULT NULL
) RETURNS SETOF perfis
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
    v_id uuid;
    v_email text;
    v_row perfis;
BEGIN
    IF public.perfil_cargo() <> 'admin' THEN
        RAISE EXCEPTION 'Apenas o admin pode gerenciar usuários.';
    END IF;
    IF p_cargo IS NULL OR p_cargo NOT IN ('monitor', 'analista', 'supervisor', 'admin') THEN
        RAISE EXCEPTION 'Cargo inválido.';
    END IF;

    IF p_id IS NULL THEN
        SELECT u.id::uuid, u.email::text INTO v_id, v_email
        FROM auth.users u
        WHERE lower(u.email) = lower(p_email);
        IF v_id IS NULL THEN
            RAISE EXCEPTION 'Nenhum login encontrado com este e-mail. Peça para a pessoa entrar uma vez com o Google.';
        END IF;
    ELSE
        v_id := p_id;
        SELECT u.email::text INTO v_email FROM auth.users u WHERE u.id = v_id;
    END IF;

    INSERT INTO perfis (id, nome, email, cargo)
    VALUES (
        v_id,
        COALESCE(NULLIF(TRIM(p_nome), ''), split_part(COALESCE(v_email, p_email, ''), '@', 1))::text,
        lower(COALESCE(v_email, p_email))::text,
        p_cargo
    )
    ON CONFLICT (id) DO UPDATE
        SET nome = EXCLUDED.nome, email = EXCLUDED.email, cargo = EXCLUDED.cargo
    RETURNING * INTO v_row;
    -- RETURN NEXT (e não RETURN v_row): com RETURNS SETOF, "RETURN v_row"
    -- encerra sem devolver linha e o front recebe null.
    RETURN NEXT v_row;
END;
$$;

-- Remove apenas a linha de perfis (o login em auth.users permanece).
-- Exclusiva do admin. Cuidado: qualidade/reports ligados cascoteiam junto.
CREATE OR REPLACE FUNCTION public.admin_perfil_excluir(p_id uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
    IF public.perfil_cargo() <> 'admin' THEN
        RAISE EXCEPTION 'Apenas o admin pode excluir usuários.';
    END IF;
    DELETE FROM perfis WHERE id = p_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_perfis_listar() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_perfil_salvar(uuid, text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_perfil_excluir(uuid) TO authenticated;

-- ============================================================
-- RLS de perfis: própria linha para o usuário comum, tudo para admin.
-- Sem consultar perfis dentro das políticas (sem recursão).
-- ============================================================
ALTER TABLE perfis ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "perfis_sel_proprio" ON perfis;
CREATE POLICY "perfis_sel_proprio" ON perfis
    FOR SELECT TO authenticated USING (auth.uid() = id);

DROP POLICY IF EXISTS "perfis_ins_proprio" ON perfis;
CREATE POLICY "perfis_ins_proprio" ON perfis
    FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "perfis_upd_proprio" ON perfis;
CREATE POLICY "perfis_upd_proprio" ON perfis
    FOR UPDATE TO authenticated
    USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

-- Admin gerencia todos os perfis (a página admin.html usa as RPCs acima,
-- mas o acesso direto à tabela também fica liberado só para admin).
DROP POLICY IF EXISTS "perfis_admin_todos" ON perfis;
CREATE POLICY "perfis_admin_todos" ON perfis
    FOR ALL TO authenticated
    USING (public.perfil_cargo() = 'admin')
    WITH CHECK (public.perfil_cargo() = 'admin');

-- Autenticados veem nome/e-mail de supervisores e admins
-- (preenche destinatários do encaminhamento de reports).
DROP POLICY IF EXISTS "perfis_gestores_select" ON perfis;
CREATE POLICY "perfis_gestores_select" ON perfis
    FOR SELECT TO authenticated USING (cargo IN ('supervisor', 'admin'));

-- ============================================================
-- Seed: cria perfil 'monitor' para logins que ainda não têm.
-- ============================================================
INSERT INTO perfis (id, nome, email, cargo)
SELECT u.id,
       COALESCE(NULLIF(TRIM(u.raw_user_meta_data->>'full_name'), ''), split_part(u.email, '@', 1)),
       u.email,
       'monitor'
FROM auth.users u
LEFT JOIN perfis p ON p.id = u.id
WHERE p.id IS NULL
  AND lower(u.email) ~ '@(konecta\.com|latam\.com|outsourcing-account\.com)$'
ON CONFLICT DO NOTHING;
