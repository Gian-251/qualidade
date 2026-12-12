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
            '</div>' +
        '</div>';

    document.body.insertBefore(nav, document.body.firstChild);
})();