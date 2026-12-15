-- Permite que o login com Google grave o próprio perfil em public.perfis.
-- Rode no SQL Editor do Supabase. Não altera cargos nem dados existentes.

DROP POLICY IF EXISTS "perfis_autenticado_proprio" ON public.perfis;

CREATE POLICY "perfis_autenticado_proprio" ON public.perfis
FOR ALL
TO authenticated
USING ((select auth.uid()) = id)
WITH CHECK ((select auth.uid()) = id);
