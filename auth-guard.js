// auth-guard.js - Bloqueia o acesso a páginas sem autenticação.
// Inclua este script nas páginas que devem exigir login (radar, lea, index, etc.)
// Se não houver sessão (ou e-mail fora dos domínios), redireciona para a tela de login.
import { getSession } from './auth.js';

const user = await getSession();

const emailPermitido = user && (
    user.email.endsWith('@konecta.com') ||
    user.email.endsWith('@latam.com') ||
    user.email.endsWith('@outsourcing-account.com')
);

if (!emailPermitido) {
    // Descobre a página atual (ex: "radar.html") para voltar depois do login
    const paginaAtual = window.location.pathname.split('/').pop() || 'qualidade.html';
    // Redireciona para a tela de login levando o destino original
    window.location.href = `login.html?redirect=${encodeURIComponent(paginaAtual)}`;
}