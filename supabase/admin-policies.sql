-- ============================================================
-- POLÍTICAS RLS ADICIONAIS PARA ADMIN
-- Execute este script no SQL Editor do Supabase
-- ============================================================
-- IMPORTANTE: políticas de perfis NÃO podem consultar perfis (recursão).
-- A validação de cargo usa public.perfil_cargo(), definida em perfis-google.sql.

-- Admin pode acessar TODOS os perfis (para a página admin.html)
DROP POLICY IF EXISTS "perfis_admin_todos" ON perfis;
CREATE POLICY "perfis_admin_todos" ON perfis
FOR ALL
USING (public.perfil_cargo() = 'admin')
WITH CHECK (public.perfil_cargo() = 'admin');

-- Admin pode acessar TODAS as monitorias da tabela qualidade
DROP POLICY IF EXISTS "qualidade_admin_todos" ON qualidade;
CREATE POLICY "qualidade_admin_todos" ON qualidade
FOR ALL
USING (public.perfil_cargo() = 'admin')
WITH CHECK (public.perfil_cargo() = 'admin');

-- Supervisor também pode ver todas as monitorias (opcional - descomente se quiser)
-- CREATE POLICY "qualidade_supervisor_todos" ON qualidade
-- FOR SELECT
-- USING (public.perfil_cargo() = 'supervisor');