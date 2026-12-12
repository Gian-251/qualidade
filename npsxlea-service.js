// npsxlea-service.js — Camada de dados Supabase para NPSxLEA.html
// Substitui o "db" (Firestore-like) e o "room" (presença) que eram do Claude.
import { supabase } from './supabase-client.js';

// Firestore-like sobre Supabase:
//   db.doc("config/cols").set/update/onSnapshot
//   db.doc("casos/<id>").set/update/delete
//   db.collection("casos").limit(...).onSnapshot
export function createDbAdapter() {
  return {
    doc(path) {
      const [coll, id] = path.split('/');
      return {
        async set(data) {
          if (coll === 'config') {
            await supabase.from('npslea_config').upsert({
              id,
              cols: (data && data.list) || [],
              updated_at: new Date().toISOString(),
            });
          } else if (coll === 'casos') {
            await supabase.from('npslea_casos').upsert({
              id,
              n: (data && data._n) || 0,
              d: data || {},
              updated_at: new Date().toISOString(),
            });
          }
        },
        async update(data) {
          if (coll === 'config') {
            await supabase
              .from('npslea_config')
              .update({ cols: data.list, updated_at: new Date().toISOString() })
              .eq('id', id);
          } else if (coll === 'casos') {
            const { data: cur } = await supabase
              .from('npslea_casos')
              .select('d')
              .eq('id', id)
              .maybeSingle();
            const merged = { ...(cur?.d || {}), ...data };
            await supabase
              .from('npslea_casos')
              .update({ d: merged, updated_at: new Date().toISOString() })
              .eq('id', id);
          }
        },
        async delete() {
          if (coll === 'casos') {
            await supabase.from('npslea_casos').delete().eq('id', id);
          }
        },
        onSnapshot(cb) {
          const load = async () => {
            const { data } = await supabase
              .from('npslea_config')
              .select('cols')
              .eq('id', id)
              .maybeSingle();
            cb({ exists: !!data, data: () => ({ list: data?.cols || [] }) });
          };
          load();
          return supabase
            .channel('cfg-' + id)
            .on(
              'postgres_changes',
              { event: '*', schema: 'public', table: 'npslea_config', filter: 'id=eq.' + id },
              load
            )
            .subscribe();
        },
      };
    },
    collection() {
      return {
        limit() {
          return this;
        },
        onSnapshot(cb) {
          const load = async () => {
            const { data, error } = await supabase
              .from('npslea_casos')
              .select('id, n, d')
              .order('n', { ascending: true })
              .limit(1000);
            if (error) {
              console.error('Erro ao carregar casos:', error);
              cb({ docs: [] });  // chama callback com dados vazios em vez de retornar
              return;
            }
            cb({
              docs: (data || []).map((x) => ({ id: x.id, data: () => x.d || {} })),
            });
          };
          load();
          return supabase
            .channel('casos')
            .on(
              'postgres_changes',
              { event: '*', schema: 'public', table: 'npslea_casos' },
              load
            )
            .subscribe();
        },
      };
    },
  };
}

// Presença (quem está online / em qual caso) no lugar do "room".
export function createRoomAdapter(getUserId) {
  return {
    async presence(state) {
      const me = getUserId();
      if (!me) return;
      await supabase.from('npslea_presence').upsert({
        user_id: me,
        nome: (state && state.nome) || '',
        avatar_url: (state && state.avatar) || '',
        caso_id: (state && state.id) || null,
        last_seen: new Date().toISOString(),
      });
    },
    onPeers(cb) {
      const me = getUserId();
      const load = async () => {
        const cutoff = new Date(Date.now() - 30000).toISOString();
        const { data } = await supabase
          .from('npslea_presence')
          .select('user_id, nome, caso_id, avatar_url')
          .gte('last_seen', cutoff);
        const peers = (data || [])
          .filter((p) => p.user_id !== me)
          .map((p) => ({ sameTab: false, presence: { id: p.caso_id, nome: p.nome, avatar: p.avatar_url } }));
        cb({ peers });
      };
      load();
      return supabase
        .channel('presence')
        .on(
          'postgres_changes',
          { event: '*', schema: 'public', table: 'npslea_presence' },
          load
        )
        .subscribe();
    },
  };
}

// Download de Blob no navegador (substitui claude.use("downloads").save).
export function downloadBlob(filename, data) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(data);
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}