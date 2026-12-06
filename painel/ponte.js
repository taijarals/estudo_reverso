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
  post('streamlit:setFrameHeight', { height: 900 });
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
