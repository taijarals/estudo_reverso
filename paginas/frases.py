import streamlit as st

from lib import db, ui

c = ui.concurso_atual()
st.title("🎧 Frases de fixação")
fr = db.frases(c["id"])
if fr.empty:
    st.info("Nenhuma frase cadastrada ainda.")
    st.stop()

busca = st.text_input("Buscar", placeholder="ex.: p-valor, idempotência, LDO")
provas = st.pills("Prova", sorted(fr["prova"].unique()), selection_mode="multi")
if provas:
    fr = fr[fr["prova"].isin(provas)]
if busca:
    fr = fr[fr["texto"].str.contains(busca, case=False, regex=False)
            | fr["assunto"].str.contains(busca, case=False, regex=False)]

st.caption(f"{len(fr)} frases")
for (codigo, assunto), g in fr.groupby(["codigo", "assunto"], sort=False):
    st.markdown(f"#### {codigo} — {assunto}")
    st.markdown("\n".join(f"- **F{f.numero}** — {f.texto}" for f in g.itertuples()))
