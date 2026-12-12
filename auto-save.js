// auto-save.js - Salva automaticamente alterações no Supabase (tabela: qualidade)
// Inclua este script nos seus HTMLs após config.js, auth.js e monitoria-service.js
// Exemplo: <script type="module" src="auto-save.js"></script>

import { upsertQualidade, fetchQualidade } from './monitoria-service.js';
import { getSession } from './auth.js';

// Estado do auto-save
let autoSaveEnabled = true;
let currentUser = null;
let pendingSave = null;
const SAVE_DELAY_MS = 800; // debounce para não salvar a cada tecla

// Elemento de feedback visual
let toastEl = null;

function initToast() {
    if (toastEl) return;
    toastEl = document.createElement('div');
    toastEl.style.cssText = `
        position: fixed; bottom: 20px; left: 50%; transform: translateX(-50%);
        background: #2800C8; color: white; padding: 8px 16px; border-radius: 6px;
        font-size: 13px; z-index: 9999; opacity: 0; transition: opacity 0.3s;
        pointer-events: none;
    `;
    document.body.appendChild(toastEl);
}

function showToast(message, type = 'info') {
    initToast();
    toastEl.textContent = message;
    toastEl.style.background = type === 'success' ? '#146b3a' : type === 'error' ? '#b00000' : '#2800C8';
    toastEl.style.opacity = 1;
    setTimeout(() => { toastEl.style.opacity = 0; }, 2000);
}

/**
 * Inicializa o auto-save para todos os campos editáveis de um container.
 * @param {string|HTMLElement} container Seletor ou elemento do container.
 * @param {object} options { idField: 'data-id', userId: 'uuid-do-usuario' }
 */
export function initAutoSave(container, options = {}) {
    const el = typeof container === 'string' ? document.querySelector(container) : container;
    if (!el) {
        console.warn('auto-save: container não encontrado', container);
        return;
    }

    currentUser = options.userId || currentUser;
    if (!currentUser) {
        console.warn('auto-save: userId não fornecido. Faça login primeiro.');
        return;
    }

    const idField = options.idField || 'data-id';

    // Escuta mudanças em inputs, selects, textarea e contenteditable
    el.addEventListener('input', async (e) => {
        if (!autoSaveEnabled || !currentUser) return;

        const target = e.target.closest('input, select, textarea, [contenteditable="true"]');
        if (!target) return;

        const recordId = target.dataset[idField] || target.closest(`[${idField}]`)?.dataset[idField];
        if (!recordId) return; // Não tem ID, não sabe onde salvar

        // Monta o objeto com o valor do campo
        const fieldName = target.name || target.id || target.dataset.field;
        const value = target.isContentEditable ? target.innerText : target.value;

        if (!fieldName) return;

        await scheduleSave(recordId, { [fieldName]: value });
    });

    // Escuta cliques em botões de excluir dentro do container
    el.addEventListener('click', async (e) => {
        const btn = e.target.closest('[data-delete-id]');
        if (!btn) return;
        e.preventDefault();
        const id = btn.dataset.deleteId;
        if (confirm('Excluir este registro?')) {
            try {
                const { deleteQualidade } = await import('./monitoria-service.js');
                await deleteQualidade(id);
                showToast('Registro excluído com sucesso', 'success');
                // Recarrega a lista se houver função global
                if (window.onQualidadeDelete) window.onQualidadeDelete(id);
            } catch (err) {
                showToast('Erro ao excluir: ' + err.message, 'error');
            }
        }
    });
}

/**
 * Debounce: agrupa múltiplas alterações rápidas em uma única gravação.
 */
async function scheduleSave(recordId, updates) {
    if (pendingSave) clearTimeout(pendingSave);
    pendingSave = setTimeout(async () => {
        try {
            await upsertQualidade({ id: recordId, ...updates, monitor_id: currentUser });
            showToast('Salvo no banco de dados', 'success');
        } catch (err) {
            showToast('Erro ao salvar: ' + err.message, 'error');
        }
        pendingSave = null;
    }, SAVE_DELAY_MS);
}

/**
 * Carrega dados iniciais da tabela qualidade para preencher a tabela/interface.
 * @param {Function} renderCallback Função que recebe os dados e renderiza a UI.
 */
export async function loadQualidade(renderCallback, userId) {
    if (!userId) userId = currentUser;
    if (!userId) throw new Error('Usuário não autenticado');

    try {
        const data = await fetchQualidade(userId);
        if (renderCallback) renderCallback(data);
        showToast(`${data.length} registro(s) carregado(s)`, 'success');
        return data;
    } catch (err) {
        showToast('Erro ao carregar dados: ' + err.message, 'error');
        throw err;
    }
}

/**
 * Desabilita o auto-save temporariamente.
 */
export function disableAutoSave() {
    autoSaveEnabled = false;
}

/**
 * Habilita o auto-save.
 */
export function enableAutoSave() {
    autoSaveEnabled = true;
}