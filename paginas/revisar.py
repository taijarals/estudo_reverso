"""Revisar: erradas e em branco com gabarito, justificativa e conceitos-chave."""
import html
import json

import streamlit as st

from lib import concurso_atual, db

st.session_state.pop("rodada_terminada", None)
u = st.session_state["usuario"]
uid = int(u["id"])
c = concurso_atual.obter()
cid = int(c["id"])

RES = {"Errado": "Errado", "Em branco": "Em branco"}
RESP = {"C": "Certo", "E": "Errado", "B": "Em branco"}

with st.container(key="pagina_revisar"):
    sit = db.situacao(cid, uid) if db.usa_banco(cid) else None
    pend = sit["pendentes"] if sit else int((~db.para_revisar(cid, uid, False)["revisada"]).sum())
    trava = f" Questões novas são liberadas com menos de {sit['trava']} pendentes." if sit else ""
    st.html(f"<p class='er-kicker'>{html.escape(c['rotulo'])} · revisar</p>"
            f"<h1 class='er-h2'>{pend} para revisar</h1>"
            f"<p class='er-lede'>Erradas e em branco, das rodadas mais recentes para as mais antigas.{trava}</p>")
    todas = st.toggle("Mostrar também as já revisadas", key="rev_todas")
    df = db.para_revisar(cid, uid, incluir_revisadas=todas)

    if df.empty:
        st.success("Nada para revisar por aqui.")
        st.stop()

    assuntos = ["Todos os assuntos"] + sorted({f"{r.codigo} · {r.assunto}" for r in df.itertuples()})
    filtro = st.selectbox("Assunto", assuntos, key="rev_assunto", label_visibility="collapsed")
    if filtro != assuntos[0]:
        df = df[(df["codigo"] + " · " + df["assunto"]) == filtro]

    def alternar(qid: int, chave: str):
        db.marcar_revisada_q(uid, qid, st.session_state[chave])

    for r in df.itertuples():
        with st.container(border=True, key=f"rev_{r.rodada_id}_{r.questao_id}"):
            meta = f"{r.rodada} · questão {r.numero} · {r.codigo}"
            if isinstance(r.subitem, str) and r.subitem:
                meta += f" · subitem {r.subitem}"
            st.html(f"<p class='er-kicker'>{html.escape(meta)} · {html.escape(r.assunto)}</p>"
                    f"<p class='er-enunciado-p'>{html.escape(r.enunciado)}</p>"
                    f"<p class='er-res er-res-{'e' if r.resultado == 'Errado' else 'b'}'>{RES[r.resultado]} · "
                    f"você: {RESP.get(r.resposta, r.resposta)} · gabarito: <b>{RESP[r.gabarito]}</b></p>")
            if isinstance(r.justificativa, str) and r.justificativa.strip():
                st.markdown(f"**Por quê:** {r.justificativa}")
            conceitos = r.conceitos if isinstance(r.conceitos, list) else json.loads(r.conceitos or "[]")
            if conceitos:
                st.markdown("**Conceitos-chave:**\n" + "\n".join(
                    f"- **{k['nome']}** — {k['explicacao']}" for k in conceitos))
            with st.container(horizontal=True, vertical_alignment="center", gap="medium"):
                chave = f"chk_{r.questao_id}"
                st.checkbox("Revisada", value=bool(r.revisada), key=chave,
                            on_change=alternar, args=(int(r.questao_id), chave))
                st.space("stretch")
                if r.questao_status == "contestada":
                    st.caption("Contestada · em análise")
                else:
                    with st.popover("Contestar", type="tertiary"):
                        motivo = st.text_area("O que está errado nesta questão?", key=f"mot_{r.questao_id}")
                        if st.button("Enviar contestação", key=f"cont_{r.questao_id}"):
                            db.contestar(uid, int(r.questao_id), motivo)
                            st.rerun()
