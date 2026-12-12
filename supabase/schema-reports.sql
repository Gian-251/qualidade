-- ============================================================
-- SCHEMA: Encaminhamento de Reports por e-mail (Gmail) + Contagem mensal
-- Tabelas: reports_enviados (contagem/status) e respostas_supervisores (feedback)
-- Execute este script no SQL Editor do Supabase (uma vez).
-- ============================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ------------------------------------------------------------
-- 1) Reports encaminhados pelos monitores
--    Cada clique em "Encaminhar" grava 1 linha => contagem por monitor/mês.
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reports_enviados (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    monitor_id UUID REFERENCES perfis(id) ON DELETE CASCADE NOT NULL,
    monitor_nome TEXT,
    monitor_email TEXT,
    agente TEXT,
    celula TEXT,
    supervisor TEXT,               -- nome do supervisor (copiado do report)
    turma TEXT,                    -- turma/célula (para filtrar respostas)
    assunto TEXT,
    destinatarios JSONB DEFAULT '[]'::jsonb,   -- [{ "email": "...", "nome": "..." }]
    corpo TEXT,
    status TEXT NOT NULL DEFAULT 'encaminhado' CHECK (status IN ('encaminhado','respondido')),
    criado_em TIMESTAMPTZ DEFAULT now()
);

-- ------------------------------------------------------------
-- 2) Respostas dos supervisores (aplicou ou não o feedback na turma)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS respostas_supervisores (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    report_id UUID REFERENCES reports_enviados(id) ON DELETE CASCADE NOT NULL,
    supervisor_id UUID REFERENCES perfis(id) ON DELETE CASCADE NOT NULL,
    feedback_aplicado BOOLEAN,
    comentario TEXT,
    respondido_em TIMESTAMPTZ DEFAULT now()
);

-- ------------------------------------------------------------
-- Row Level Security (obrigatório)
-- ------------------------------------------------------------
ALTER TABLE reports_enviados ENABLE ROW LEVEL SECURITY;
ALTER TABLE respostas_supervisores ENABLE ROW LEVEL SECURITY;

-- reports_enviados: monitor controla os próprios reports
DROP POLICY IF EXISTS "reports_monitor_proprio" ON reports_enviados;
CREATE POLICY "reports_monitor_proprio" ON reports_enviados
    FOR ALL USING (auth.uid() = monitor_id) WITH CHECK (auth.uid() = monitor_id);

-- reports_enviados: supervisor/admin leem todos
DROP POLICY IF EXISTS "reports_supervisor_admin_select" ON reports_enviados;
CREATE POLICY "reports_supervisor_admin_select" ON reports_enviados
    FOR SELECT USING (
        EXISTS (SELECT 1 FROM perfis WHERE perfis.id = auth.uid() AND perfis.cargo IN ('supervisor','admin'))
    );

-- reports_enviados: supervisor/admin podem atualizar (marcar como respondido)
DROP POLICY IF EXISTS "reports_supervisor_admin_update" ON reports_enviados;
CREATE POLICY "reports_supervisor_admin_update" ON reports_enviados
    FOR UPDATE USING (
        EXISTS (SELECT 1 FROM perfis WHERE perfis.id = auth.uid() AND perfis.cargo IN ('supervisor','admin'))
    );

-- respostas_supervisores: supervisor cria/edita apenas as próprias respostas
DROP POLICY IF EXISTS "respostas_proprio" ON respostas_supervisores;
CREATE POLICY "respostas_proprio" ON respostas_supervisores
    FOR ALL USING (auth.uid() = supervisor_id) WITH CHECK (auth.uid() = supervisor_id);

-- respostas_supervisores: admin lê todas
DROP POLICY IF EXISTS "respostas_admin_select" ON respostas_supervisores;
CREATE POLICY "respostas_admin_select" ON respostas_supervisores
    FOR SELECT USING (
        EXISTS (SELECT 1 FROM perfis WHERE perfis.id = auth.uid() AND perfis.cargo = 'admin')
    );

-- ------------------------------------------------------------
-- Permite que QUALQUER usuário autenticado veja nome/e-mail de supervisores e
-- admins, para preencher automaticamente os destinatários do encaminhamento.
-- (monitor não vê o cadastro completo de outros monitores)
-- ------------------------------------------------------------
DROP POLICY IF EXISTS "perfis_supervisores_admin_para_autenticado" ON perfis;
CREATE POLICY "perfis_supervisores_admin_para_autenticado" ON perfis
    FOR SELECT USING (auth.role() = 'authenticated' AND cargo IN ('supervisor','admin'));

-- ------------------------------------------------------------
-- Índices
-- ------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_reports_monitor ON reports_enviados(monitor_id, criado_em DESC);
CREATE INDEX IF NOT EXISTS idx_reports_supervisor ON reports_enviados(supervisor);
CREATE INDEX IF NOT EXISTS idx_respostas_report ON respostas_supervisores(report_id);
CREATE INDEX IF NOT EXISTS idx_respostas_supervisor ON respostas_supervisores(supervisor_id);