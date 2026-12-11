/* Marcação "revisada" nas questões do painel CGU.
   Guarda as marcações no banco do Estudo Reverso (tabela revisoes), pelo Streamlit. */
(() => {
  const $ = s => document.querySelector(s);
  const css = document.createElement('style');
  css.textContent = `
.rv{display:inline-flex;align-items:center;gap:6px;cursor:pointer;font-weight:600;color:var(--ink)}
.rv input{width:18px;height:18px;margin:0;accent-color:var(--ink);cursor:pointer}
.q.rv-ok>p{opacity:.5}
.rvbar{display:flex;gap:16px;flex-wrap:wrap;align-items:center;margin:10px 0 4px;font-size:13px;color:var(--mute)}
.rvbar b{color:var(--ink)}
.rv-hide .q.rv-ok,.rv-so .q.rv-certa{display:none}
.rvtag{display:inline-block;margin-left:8px;font-size:12px;font-weight:600;color:var(--mute);white-space:nowrap}`;
  (document.head || document.documentElement).appendChild(css);

  let col = null, estado = 'carregando', ocultar = false, verCertas = false, marks = new Map();
  const pend = new Map();
  const chave = (r, n) => (r + '-' + n).replace(/[^A-Za-z0-9_.~:@+-]/g, '_');
  const lerQ = q => {
    const s = q.querySelector('.meta span');
    const m = s && s.textContent.match(/^(R\d+)\s*·\s*questão\s+(.+)$/);
    return m ? { r: m[1], n: m[2].trim() } : null;
  };
  const ctx = () => {
    const c = $('#dlgc');
    return {
      a: c?.querySelector('h2')?.textContent || '',
      d: (c?.querySelector('.kicker')?.textContent || '').split(' · ').slice(1).join(' · ')
    };
  };
  const AVISO = {
    carregando: 'Carregando suas marcações de revisão…',
    lento: 'Suas marcações de revisão ainda não carregaram. Elas aparecem aqui assim que chegarem.',
    erro: 'As marcações de revisão não estão disponíveis nesta visualização.',
    leitura: 'Esta visualização não pode salvar marcações de revisão.'
  };

  function dialogo() {
    const c = $('#dlgc');
    if (!c) return;
    const qs = [...c.querySelectorAll('.q')];
    if (!qs.length) return;
    let bar = c.querySelector('.rvbar');
    if (!bar) {
      bar = document.createElement('div');
      bar.className = 'rvbar';
      const ps = c.querySelectorAll(':scope > p.small');
      (ps[ps.length - 1] || c.querySelector('h2') || c.firstChild).after(bar);
    }
    let feitas = 0, total = 0, nCertas = 0;
    for (const q of qs) {
      const certa = !!q.querySelector('.meta .res-Certo');
      q.classList.toggle('rv-certa', certa);
      if (certa) nCertas++;
      const id = lerQ(q);
      if (!id) continue;
      const k = chave(id.r, id.n), ok = marks.has(k);
      if (!certa || verCertas) { total++; if (ok) feitas++; }
      q.classList.toggle('rv-ok', ok);
      let lab = q.querySelector('.rv');
      if (!lab && estado === 'ok') {
        lab = document.createElement('label');
        lab.className = 'rv';
        const i = document.createElement('input');
        i.type = 'checkbox';
        Object.assign(i.dataset, { k, r: id.r, n: id.n });
        lab.append(i, document.createTextNode('revisada'));
        q.querySelector('.meta').prepend(lab);
      }
      if (lab) { const i = lab.querySelector('input'); i.checked = ok; i.disabled = estado !== 'ok' || pend.has(k); }
    }
    c.classList.toggle('rv-hide', ocultar && estado === 'ok');
    c.classList.toggle('rv-so', !verCertas);
    bar.textContent = '';
    const caixa = (id, marcado, texto) => {
      const l = document.createElement('label');
      l.className = 'rv';
      const i = document.createElement('input');
      i.type = 'checkbox'; i.id = id; i.checked = marcado;
      l.append(i, document.createTextNode(texto));
      return l;
    };
    const vazio = !verCertas && nCertas === qs.length;
    if (estado === 'ok') {
      const b = document.createElement('b');
      b.textContent = vazio ? 'Nenhuma questão errada ou em branco neste assunto.'
        : `${feitas} de ${total} ${verCertas ? '' : 'erradas e em branco '}revisadas`;
      bar.append(b);
      if (!vazio) bar.append(caixa('rvocultar', ocultar, 'esconder as revisadas'));
    } else {
      const s = document.createElement('span');
      s.textContent = vazio ? 'Nenhuma questão errada ou em branco neste assunto.' : (AVISO[estado] || AVISO.erro);
      bar.append(s);
    }
    if (nCertas) bar.append(caixa('rvcertas', verCertas, `mostrar também as certas (${nCertas})`));
  }

  function lista() {
    const ul = $('#plist');
    if (!ul) return;
    const cont = {};
    for (const v of marks.values()) cont[v.a] = (cont[v.a] || 0) + 1;
    for (const pt of ul.querySelectorAll('.pt')) {
      pt.querySelector('.rvtag')?.remove();
      const t = pt.cloneNode(true);
      t.querySelector('.tag')?.remove();
      const n = estado === 'ok' ? cont[t.textContent.trim()] : 0;
      if (n) {
        const s = document.createElement('span');
        s.className = 'rvtag';
        s.textContent = `\u2713 ${n} revisada${n > 1 ? 's' : ''}`;
        pt.append(s);
      }
    }
  }
  // Avisa o painel (tabela de assuntos) para recalcular os subitens revisados.
  const avisar = () => { if (estado === 'ok') window.dispatchEvent(new CustomEvent('revisoes', { detail: [...marks.keys()] })); };
  const tudo = () => { dialogo(); lista(); avisar(); };

  document.addEventListener('change', async e => {
    const i = e.target;
    if (i.id === 'rvocultar') { ocultar = i.checked; dialogo(); return; }
    if (i.id === 'rvcertas') { verCertas = i.checked; dialogo(); return; }
    const k = i.dataset?.k;
    if (!k || estado !== 'ok' || pend.has(k)) return;
    const marcar = i.checked, v = ctx();
    pend.set(k, marcar ? v : null);
    if (marcar) marks.set(k, v); else marks.delete(k);
    tudo();
    ER.enviar({ acao: 'revisar', r: i.dataset.r, n: i.dataset.n, marcar });
  });

  const obs = sel => { const el = $(sel); if (el) new MutationObserver(tudo).observe(el, { childList: true }); };
  obs('#dlgc'); obs('#plist');

  // Marcações vêm do banco (Supabase) a cada atualização do Streamlit.
  const timer = setTimeout(() => { if (estado === 'carregando') { estado = 'lento'; tudo(); } }, 10000);
  ER.aoReceberMarcas((m, args) => {
    clearTimeout(timer);
    marks = new Map(Object.entries(m).map(([k, v]) => [k, { a: String(v.a || ''), d: String(v.d || '') }]));
    pend.clear();
    estado = args && args.erro ? 'erro' : 'ok';
    tudo();
  });

})();
