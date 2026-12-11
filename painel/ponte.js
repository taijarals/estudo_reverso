/* Ponte entre o painel (iframe) e o Streamlit, no protocolo de componentes do Streamlit.
   O Streamlit manda os dados e as marcações de revisão; o painel devolve as ações. */
window.ER = (() => {
  let cbDados = null, cbMarcas = null, versao = null, ultimo = null, seq = 0;
  const post = (type, extra) =>
    window.parent.postMessage(Object.assign({ isStreamlitMessage: true, type }, extra || {}), '*');
  const entregar = () => {
    if (!ultimo) return;
    if (cbDados && ultimo.versao !== versao) { versao = ultimo.versao; cbDados(ultimo.dados, ultimo); }
    if (cbMarcas) cbMarcas(ultimo.marcas || {}, ultimo);
  };
  window.addEventListener('message', e => {
    const d = e.data;
    if (!d || d.type !== 'streamlit:render') return;
    ultimo = d.args || {};
    entregar();
  });
  post('streamlit:componentReady', { apiVersion: 1 });

  // O iframe do Streamlit não rola: ele cresce até a altura do painel inteiro
  // e quem rola é a página do Streamlit.
  let alturaAtual = 0;
  const ajustarAltura = () => {
    // mede o conteúdo (body), não o documento: o documento nunca fica menor que o próprio iframe
    const h = Math.ceil(document.body ? document.body.scrollHeight : document.documentElement.scrollHeight);
    if (Math.abs(h - alturaAtual) > 1) { alturaAtual = h; post('streamlit:setFrameHeight', { height: h }); }
  };
  const ro = new ResizeObserver(ajustarAltura);
  ro.observe(document.documentElement);
  if (document.body) ro.observe(document.body); else window.addEventListener('DOMContentLoaded', () => ro.observe(document.body));
  window.addEventListener('load', ajustarAltura);
  setInterval(ajustarAltura, 1000);

  // Como o iframe é alto, a janela de um assunto precisa abrir na parte da tela
  // que está visível, e não no meio do painel.
  const visivel = () => {
    try {
      const r = window.frameElement.getBoundingClientRect();
      return { topo: Math.max(0, -r.top), altura: window.parent.innerHeight };
    } catch { return { topo: window.scrollY, altura: window.innerHeight }; }
  };
  const posicionar = d => {
    if (!d.open) return;
    const v = visivel(), margem = Math.round(v.altura * 0.04);
    Object.assign(d.style, { margin: '0 auto', top: (v.topo + margem) + 'px', bottom: 'auto' });
    const corpo = d.querySelector('.dlg');
    if (corpo) corpo.style.maxHeight = Math.round(v.altura * 0.86) + 'px';
  };
  const abrir = HTMLDialogElement.prototype.showModal;
  HTMLDialogElement.prototype.showModal = function () {
    abrir.call(this);
    posicionar(this);
    const d = this, aoRolar = () => posicionar(d);
    try { window.parent.addEventListener('scroll', aoRolar, true); window.parent.addEventListener('resize', aoRolar); } catch {}
    d.addEventListener('close', () => {
      try { window.parent.removeEventListener('scroll', aoRolar, true); window.parent.removeEventListener('resize', aoRolar); } catch {}
    }, { once: true });
  };
  return {
    aoReceberDados(cb) { cbDados = cb; entregar(); },
    aoReceberMarcas(cb) { cbMarcas = cb; entregar(); },
    enviar(v) {
      seq++;
      post('streamlit:setComponentValue', {
        value: Object.assign({ seq: Date.now() + '-' + seq }, v), dataType: 'json'
      });
    }
  };
})();
