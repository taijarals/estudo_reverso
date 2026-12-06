import streamlit as st

from lib import db, ui

c = ui.concurso_atual()
q = db.questoes(c["id"])
prio = db.prioridades(c["id"])
st.title("📝 Revisão")

if q.empty:
    st.info("Ainda não há questões respondidas neste concurso.")
    st.stop()

# Assuntos na ordem de prioridade; os que têm pendência primeiro
prio = prio[prio["questoes"] > 0].sort_values(["pendentes", "pontos_em_jogo"], ascending=[False, False]) \
    if st.toggle("Pendentes primeiro", value=True) else prio[prio["questoes"] > 0]
codigos = prio["codigo"].tolist()
rotulo = {r.codigo: f"{r.codigo} · {r.assunto} — {r.pendentes} a revisar" for r in prio.itertuples()}

padrao = st.session_state.get("assunto_sel")
idx = codigos.index(padrao) if padrao in codigos else 0
codigo = st.selectbox("Assunto", codigos, index=idx, format_func=rotulo.get)
st.session_state["assunto_sel"] = codigo

a = prio[prio["codigo"] == codigo].iloc[0]
qa = q[q["codigo"] == codigo]
erradas = qa[qa["resultado"].isin(["Errado", "Em branco"])]
n_rev = int(erradas["revisada"].sum())

st.markdown(f"**{a['disciplina']}** · {ui.STATUS[a['status']]} · "
            f"{a['certas']} certas, {a['erradas']} erradas, {a['brancos']} em branco · "
            f"{float(a['pontos_em_jogo']):.1f} pts em jogo")

subs = db.subitens(c["id"])
subs = subs[subs["codigo"] == codigo]
with st.expander(f"O que o edital cobra ({len(subs)} subitens)"):
    for s in subs.itertuples():
        marca = "⚠️ nunca cobrado · " if s.questoes == 0 else f"{s.certas}/{s.erradas}/{s.brancos} · "
        st.markdown(f"**{s.subitem}** — {marca}{s.texto}")

if len(erradas):
    st.progress(n_rev / len(erradas), text=f"{n_rev} de {len(erradas)} erradas e em branco revisadas")

c1, c2 = st.columns(2)
mostrar_certas = c1.toggle(f"Mostrar também as certas ({int((qa['resultado'] == 'Certo').sum())})")
esconder_rev = c2.toggle("Esconder as revisadas")

lista = qa if mostrar_certas else erradas
if esconder_rev:
    lista = lista[~lista["revisada"]]


def _marcar(qid: int, chave: str):
    db.marcar_revisada(qid, st.session_state[chave])


if lista.empty:
    st.success("Nada pendente aqui. 🎉")
for r in lista.sort_values(["rodada", "numero"], ascending=[False, True]).itertuples():
    with st.container(border=True):
        cab = f"**{r.rodada} · Q{r.numero}**"
        if ui.txt(r.subitem):
            cab += f" · {r.subitem}"
        if ui.txt(r.tema):
            cab += f" · _{r.tema}_"
        st.markdown(cab)
        st.markdown(r.enunciado)
        st.markdown(
            f"{ui.RESULTADO[r.resultado]} · sua resposta: **{ui.RESPOSTA[r.resposta]}** · "
            f"gabarito: **{ui.RESPOSTA[r.gabarito]}**"
        )
        if ui.txt(r.explicacao):
            st.caption(r.explicacao)
        if ui.txt(r.observacao):
            st.caption(f"Obs.: {r.observacao}")
        if r.resultado != "Certo":
            chave = f"rev_{r.questao_id}"
            st.checkbox("Revisada", value=bool(r.revisada), key=chave,
                        on_change=_marcar, args=(int(r.questao_id), chave))

fr = db.frases(c["id"])
fr = fr[fr["codigo"] == codigo]
if not fr.empty:
    st.subheader("🎧 Frases de fixação")
    for f in fr.itertuples():
        st.markdown(f"**F{f.numero}** — {f.texto}")
