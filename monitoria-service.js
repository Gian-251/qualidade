// monitoria-service.js - Serviço de CRUD para a tabela 'qualidade' no Supabase
import { supabase } from './supabase-client.js';

// Nome da tabela conforme sua URL: /rest/v1/qualidade
const TABLE = 'qualidade';

/**
 * Obtém todas as monitorias da tabela qualidade para um usuário autenticado.
 * @param {string} userId ID do usuário logado.
 * @returns {Promise<Array>} Lista de registros.
 */
export async function fetchQualidade(userId) {
    if (!userId) throw new Error("Usuário não autenticado.");

    const { data, error } = await supabase
        .from(TABLE)
        .select('*')
        .eq('monitor_id', userId)
        .order('criado_em', { ascending: false });

    if (error) {
        console.error("Erro ao buscar qualidade:", error);
        throw error;
    }
    return data || [];
}

/**
 * Insere um novo registro na tabela qualidade.
 * @param {object} data Dados do registro.
 * @returns {Promise<object>} O registro inserido.
 */
export async function insertQualidade(data) {
    try {
        const { data: insertedData, error } = await supabase
            .from(TABLE)
            .insert([data])
            .select();

        if (error) throw error;
        return insertedData[0];
    } catch (e) {
        console.error("Erro ao inserir qualidade:", e);
        throw e;
    }
}

/**
 * Atualiza um registro existente na tabela qualidade (auto-save).
 * @param {string|number} id ID do registro.
 * @param {object> updates Campos a atualizar.
 * @returns {Promise<object>} O registro atualizado.
 */
export async function updateQualidade(id, updates) {
    try {
        const { data, error } = await supabase
            .from(TABLE)
            .update(updates)
            .eq('id', id)
            .select();

        if (error) throw error;
        return data[0];
    } catch (e) {
        console.error("Erro ao atualizar qualidade:", e);
        throw e;
    }
}

/**
 * Exclui um registro da tabela qualidade.
 * @param {string|number} id ID do registro.
 * @returns {Promise<boolean>}
 */
export async function deleteQualidade(id) {
    try {
        const { error } = await supabase
            .from(TABLE)
            .delete()
            .eq('id', id);

        if (error) throw error;
        return true;
    } catch (e) {
        console.error("Erro ao excluir qualidade:", e);
        throw e;
    }
}

/**
 * Insere ou atualiza (upsert) um registro na tabela qualidade.
 * Útil para auto-save: se o id existir, atualiza; senão, insere.
 * @param {object} data Dados do registro (incluindo id se for atualização).
 * @returns {Promise<object>}
 */
export async function upsertQualidade(data) {
    try {
        const { data: result, error } = await supabase
            .from(TABLE)
            .upsert([data], { onConflict: 'id' })
            .select();

        if (error) throw error;
        return result[0];
    } catch (e) {
        console.error("Erro ao salvar qualidade (upsert):", e);
        throw e;
    }
}

// ============================================================
// Funções de Admin - Gestão de Perfis (perfis)
// ============================================================
const PERFIS_TABLE = 'perfis';

/**
 * Lista todos os logins (com cargo) — exclusiva do admin, via RPC.
 * Retorna também quem ainda não tem linha em perfis (tem_perfil = false).
 * @returns {Promise<Array>} Lista de perfis.
 */
export async function fetchPerfis() {
    const { data, error } = await supabase.rpc('admin_perfis_listar');

    if (error) {
        console.error("Erro ao buscar perfis:", error);
        throw error;
    }
    return data || [];
}

/**
 * Cria/atualiza o perfil de um login — exclusiva do admin, via RPC.
 * Se não houver id, localiza o login pelo e-mail em auth.users.
 * @param {object} data { id?, nome, email, cargo }
 * @returns {Promise<object>} O perfil salvo.
 */
export async function insertPerfil(data) {
    try {
        const { data: insertedData, error } = await supabase.rpc('admin_perfil_salvar', {
            p_id: data.id || null,
            p_email: data.email || null,
            p_nome: data.nome || null,
            p_cargo: data.cargo
        });

        if (error) throw error;
        return insertedData;
    } catch (e) {
        console.error("Erro ao salvar perfil:", e);
        throw e;
    }
}

/**
 * Atualiza um perfil existente — exclusiva do admin, via RPC.
 * @param {string} id ID do perfil (login).
 * @param {object} updates Campos a atualizar (nome, email, cargo).
 * @returns {Promise<object>} O perfil atualizado.
 */
export async function updatePerfil(id, updates) {
    try {
        let payload = {
            nome: updates.nome,
            email: updates.email,
            cargo: updates.cargo
        };
        // Completa campos ausentes com os valores atuais.
        if (!payload.nome || !payload.email || !payload.cargo) {
            const { data: atual, error: errAtual } = await supabase
                .from(PERFIS_TABLE)
                .select('nome, email, cargo')
                .eq('id', id)
                .maybeSingle();
            if (errAtual && errAtual.code !== 'PGRST116') throw errAtual;
            if (atual) {
                payload = {
                    nome: payload.nome || atual.nome,
                    email: payload.email || atual.email,
                    cargo: payload.cargo || atual.cargo
                };
            }
        }
        return await insertPerfil({ id, ...payload });
    } catch (e) {
        console.error("Erro ao atualizar perfil:", e);
        throw e;
    }
}

/**
 * Exclui o perfil (linha em perfis) — exclusiva do admin, via RPC.
 * O login em auth.users permanece; ao entrar de novo, o perfil é recriado como monitor.
 * @param {string} id ID do perfil.
 * @returns {Promise<boolean>}
 */
export async function deletePerfil(id) {
    try {
        const { error } = await supabase.rpc('admin_perfil_excluir', { p_id: id });

        if (error) throw error;
        return true;
    } catch (e) {
        console.error("Erro ao excluir perfil:", e);
        throw e;
    }
}
