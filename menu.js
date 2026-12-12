// menu.js — Menu de navegação compartilhado entre todas as páginas.
// Edite este arquivo para alterar o menu de TODAS as páginas de uma vez.
(function () {
    // Página atual (ex: "radar.html")
    const current = (window.location.pathname.split('/').pop() || 'index.html').toLowerCase();

    const items = [
        { href: 'index.html',     icon: 'bi-file-earmark-text', label: 'Gerador de Reports' },
        { href: 'qualidade.html', icon: 'bi-bar-chart-line',    label: 'Painel de Qualidade' },
        { href: 'radar.html',     icon: 'bi-radar',             label: 'Radar de Oportunidades' },
        { href: 'lea.html',       icon: 'bi-list-check',        label: 'Validação de Interações' },
        { href: 'NPSxLEA.html',   icon: 'bi-chat-left-quote',   label: 'Monitoria NPS x LEA' },
        { href: 'supervisor.html', icon: 'bi-check2-square',    label: 'Respostas do Supervisor' },
        { href: 'admin.html',     icon: 'bi-gear',              label: 'Admin Usuários' }
    ];

    const links = items.map(function (item) {
        const ativo = item.href.toLowerCase() === current;
        return '<a class="nav-link' + (ativo ? ' active' : '') + '"' +
            (ativo ? ' aria-current="page"' : '') +
            ' href="' + item.href + '">' +
            '<i class="bi ' + item.icon + '" aria-hidden="true"></i>' + item.label + '</a>';
    }).join('');

    const nav = document.createElement('nav');
    nav.className = 'navbar navbar-expand-lg app-navbar';
    nav.setAttribute('aria-label', 'Menu de aplicativo');
    nav.innerHTML =
        '<div class="container-fluid px-3 px-lg-4">' +
            '<a class="navbar-brand d-flex align-items-center gap-2 me-3" href="index.html">' +
                '<span class="small fw-semibold fs-5">Qualidade</span>' +
            '</a>' +
            '<button class="navbar-toggler" type="button" data-bs-toggle="collapse" data-bs-target="#appNavigation" ' +
                'aria-controls="appNavigation" aria-expanded="false" aria-label="Abrir menu">' +
                '<i class="bi bi-list fs-4" aria-hidden="true"></i><span>Menu</span>' +
            '</button>' +
            '<div class="collapse navbar-collapse" id="appNavigation">' +
                '<div class="navbar-nav ms-lg-auto py-2 py-lg-0">' + links + '</div>' +
                '<a class="app-delegados" id="appDelegados" href="index.html" style="display:none">' +
                    '<i class="bi bi-inbox" aria-hidden="true"></i><span id="appDelegadosCount"></span>' +
                '</a>' +
                '<div class="app-user ms-lg-2 py-2 py-lg-0 d-flex align-items-center gap-2" id="appUser"></div>' +
                '<button class="btn btn-sm btn-outline-light ms-2" id="appLogout"><i class="bi bi-box-arrow-right" aria-hidden="true"></i> Sair</button>' +
            '</div>' +
        '</div>';

    document.body.insertBefore(nav, document.body.firstChild);

    // Indicador do usuário conectado (avatar/ícone + primeiro nome)
    (async function () {
        const box = document.getElementById('appUser');
        if (!box) return;
        try {
            const { getSession, getProfile } = await import('./auth.js');
            const user = await getSession();
            if (!user) return;

            const meta = user.user_metadata || {};
            let nome = meta.full_name || meta.name || meta.user_name || '';
            try {
                const profile = await getProfile();
                if (profile && profile.nome) nome = profile.nome;
            } catch (e) { /* perfil ainda não criado */ }

            const partes = nome.trim().split(/\s+/).filter(Boolean);
            let firstName = partes[0] || '';
            if (!firstName) {
                const local = (user.email || '').split('@')[0];
                const raw = local.split(/[._-]/)[0] || local;
                firstName = raw.charAt(0).toUpperCase() + raw.slice(1);
            }

            const avatar = meta.avatar_url || meta.picture || '';
            if (avatar) {
                const img = document.createElement('img');
                img.className = 'app-user-avatar';
                img.src = avatar;
                img.alt = '';
                img.setAttribute('referrerpolicy', 'no-referrer');
                box.appendChild(img);
            } else {
                const icon = document.createElement('i');
                icon.className = 'bi bi-person-circle app-user-icon';
                icon.setAttribute('aria-hidden', 'true');
                box.appendChild(icon);
            }

            const nameEl = document.createElement('span');
            nameEl.className = 'app-user-name';
            nameEl.textContent = firstName;
            box.appendChild(nameEl);

            if (user.email) box.title = user.email;
        } catch (e) {
            // Falha silenciosa: não quebra a navegação
        }
    })();

    // Botão de sair (disponível em todas as páginas)
    const btnLogout = document.getElementById('appLogout');
    if (btnLogout) {
        btnLogout.onclick = async () => {
            try {
                const { signOut } = await import('./auth.js');
                await signOut();
            } catch (e) {
                // ignora falha
            }
            window.location.href = 'index.html';
        };
    }

    // Contador de reports delegados (aparece para monitor @konecta.com em todas as páginas)
    (async function () {
        try {
            const badge = document.getElementById('appDelegados');
            if (!badge) return;
            const { getSession } = await import('./auth.js');
            const user = await getSession();
            if (!user) return;
            const isKonecta = (user.email || '').toLowerCase().endsWith('@konecta.com');
            if (!isKonecta) return;
            const { fetchReportesDelegadosPendentes } = await import('./reports-service.js');
            const pendentes = await fetchReportesDelegadosPendentes();
            const n = Array.isArray(pendentes) ? pendentes.length : 0;
            if (n > 0) {
                document.getElementById('appDelegadosCount').textContent = 'Reports p/ você (' + n + ')';
                badge.style.display = 'flex';
            }
        } catch (e) { /* silencioso */ }
    })();
})();