// report-email.js — Monta e abre o rascunho no Gmail corporativo (sem backend).
// O Gmail aceita a URL de compose:
//   https://mail.google.com/mail/?view=cm&fs=1&to=...&cc=...&bcc=...&su=...&body=...
// Isso abre a conta Gmail já logada do monitor, com o e-mail pronto para enviar.
import { GMAIL_AUTHUSER } from './config.js';

/**
 * Gera a URL de "compose" do Gmail com destinatários/assunto/corpo preenchidos.
 * @param {object} opts { to:[], cc:[], bcc:[], subject, body, authuser }
 * @returns {string} URL pronta para abrir.
 */
export function gmailComposeUrl({ to = [], cc = [], bcc = [], subject = '', body = '', authuser = GMAIL_AUTHUSER } = {}) {
    const params = new URLSearchParams();
    params.set('view', 'cm');
    params.set('fs', '1');
    if (to.length) params.set('to', to.join(','));
    if (cc.length) params.set('cc', cc.join(','));
    if (bcc.length) params.set('bcc', bcc.join(','));
    params.set('su', subject);
    params.set('body', body);
    if (authuser !== null && authuser !== undefined) params.set('authuser', String(authuser));
    return 'https://mail.google.com/mail/?' + params.toString();
}

/**
 * Abre o Gmail em nova aba com o rascunho pronto.
 * @param {object} opts igual a gmailComposeUrl.
 * @returns {string} URL aberta.
 */
export function openGmailCompose(opts = {}) {
    const url = gmailComposeUrl(opts);
    window.open(url, '_blank', 'noopener');
    return url;
}

/**
 * Gera e baixa um arquivo .eml (fallback para quem não consegue usar o Gmail web).
 * @param {object} opts { from, to:[], cc:[], subject, body }
 */
export function downloadEml({ from = 'Qualidade', to = [], cc = [], subject = '', body = '' } = {}) {
    const lines = [
        'From: ' + (from || 'Qualidade'),
        to.length ? 'To: ' + to.join(', ') : null,
        cc.length ? 'Cc: ' + cc.join(', ') : null,
        'Subject: ' + subject,
        'MIME-Version: 1.0',
        'Content-Type: text/plain; charset=utf-8',
        '',
        body
    ].filter(Boolean);

    const blob = new Blob([lines.join('\r\n')], { type: 'message/rfc822' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = (subject || 'report').replace(/[^\w\-]+/g, '_') + '.eml';
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}