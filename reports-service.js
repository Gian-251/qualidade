// reports-service.js — Camada de dados para encaminhamento de reports e respostas.
// Tabelas: reports_enviados e respostas_supervisores.
import { supabase } from './supabase-client.js';

const REPORTS = 'reports_enviados';
const RESPOSTAS = 'respostas_supervisores';

/**
 * Registra um report encaminhado (chamado ao clicar em "Encaminhar").
 * @param {object} payload { monitor_id, monitor_nome, monitor_email, agente, celula, supervisor, turma, assunto, destinatarios, corpo }
 * @returns {Promise<object|null>}
 */
export async function insertReport(payload) {
    const { data, error } = await supabase.from(REPORTS).insert([payload]).select();
    if (error) {
        console.error('Erro ao registrar report:', error);
        throw error;
    }
    return data ? data[0] : null;
}

/**
 * Lista todos os reports do monitor logado.
 */
export async function fetchReportsByMonitor(monitorId) {
    const { data, error } = await supabase.from(REPORTS).select('*')
        .eq('monitor_id', monitorId)
        .order('criado_em', { ascending: false });
    if (error) throw error;
    return data || [];
}

/**
 * Lista todos os reports (usado por supervisor/admin — RLS controla o acesso).
 */
export async function fetchAllReports() {
    const { data, error } = await supabase.from(REPORTS).select('*')
        .order('criado_em', { ascending: false });
    if (error) throw error;
    return data || [];
}

/**
 * Dados enxutos para a contagem mensal por monitor.
 */
export async function fetchContagemMensal() {
    const { data, error } = await supabase.from(REPORTS)
        .select('id, monitor_id, monitor_nome, monitor_email, status, criado_em')
        .order('criado_em', { ascending: false });
    if (error) throw error;
    return data || [];
}

/**
 * Respostas já dadas por um supervisor específico.
 */
export async function fetchMinhasRespostas(supervisorId) {
    const { data, error } = await supabase.from(RESPOSTAS).select('*')
        .eq('supervisor_id', supervisorId);
    if (error) throw error;
    return data || [];
}

/**
 * Grava a resposta do supervisor e marca o report como respondido.
 * @param {object} payload { report_id, supervisor_id, feedback_aplicado, comentario }
 */
export async function insertResposta(payload) {
    const { data, error } = await supabase.from(RESPOSTAS).insert([payload]).select();
    if (error) {
        console.error('Erro ao gravar resposta:', error);
        throw error;
    }
    return data ? data[0] : null;
}

export async function markReportRespondido(reportId) {
    const { error } = await supabase.from(REPORTS)
        .update({ status: 'respondido' })
        .eq('id', reportId);
    if (error) throw error;
    return true;
}