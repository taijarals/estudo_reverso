import pandas as pd
import streamlit as st

from lib import db, ui

c = ui.concurso_atual()
st.title("🧭 Subitens do edital")
s = db.subitens(c["id"])
prio = db.prioridades(c["id"])[["codigo", "pontos_em_jogo", "status"]]
s = s.merge(prio, on="codigo", how="left").sort_values(["pontos_em_jogo", "subitem"], ascending=[False, True])

nunca = s[s["questoes"] == 0]
com_falha = s[(s["erradas"] + s["brancos"]) > 0]

k1, k2, k3 = st.columns(3)
k1.metric("Subitens no edital", len(s))
k2.metric("Já cobrados", len(s) - len(nunca))
k3.metric("Nunca cobrados", len(nunca))

st.subheader("Nunca cobrados")
st.caption("Na ordem de prioridade do assunto. São lacunas mesmo em assuntos que estão indo bem.")
st.dataframe(
    pd.DataFrame({"Subitem": nunca["subitem"], "Assunto": nunca["assunto"],
                  "Status do assunto": nunca["status"].map(ui.STATUS), "Texto do edital": nunca["texto"]}),
    hide_index=True, width="stretch",
    column_config={"Texto do edital": st.column_config.TextColumn(width="large")},
)

st.subheader("Com erros ou brancos")
st.dataframe(
    pd.DataFrame({"Subitem": com_falha["subitem"], "Assunto": com_falha["assunto"],
                  "C / E / B": com_falha["certas"].astype(str) + " / " + com_falha["erradas"].astype(str)
                  + " / " + com_falha["brancos"].astype(str),
                  "Texto do edital": com_falha["texto"]}),
    hide_index=True, width="stretch",
    column_config={"Texto do edital": st.column_config.TextColumn(width="large")},
)
