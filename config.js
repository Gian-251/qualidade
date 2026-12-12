// Configuração do Supabase — GitHub Pages (Frontend Público)
// ⚠️ Use APENAS a SUPABASE_ANON_KEY aqui. Nunca exponha a service_role/secret key no navegador.
export const SUPABASE_URL = 'https://auitennrzqnogdhohfeg.supabase.co';
export const SUPABASE_ANON_KEY = 'sb_publishable_csda8oz2Hl1h4tFqovUTpw_tULE2yXr';

// Este arquivo deve ser importado por todos os módulos JS que interagem com o banco de dados.
// A chave secreta (sb_secret_...) NÃO deve ser usada aqui.

// Índice da conta Gmail (Google Workspace) usada como REMETENTE no botão "Encaminhar (Gmail)".
// O Gmail abre o rascunho em uma conta específica pelo parâmetro "authuser" (índice da conta):
//   0 = 1ª conta logada no navegador, 1 = 2ª conta, 2 = 3ª conta, e assim por diante.
// Para encaminhar SEMPRE pelo e-mail @konecta.com, ajuste este número para a posição da conta
// Konecta na lista de contas (troque de conta no Gmail para descobrir a ordem).
export const GMAIL_AUTHUSER = 0;