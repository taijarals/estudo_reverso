"""Relatórios: o relatório de desempenho que a tarefa agendada escreve a cada 5 dias, por usuário e concurso.
Mesmo formato para todos: desempenho, por disciplina, pontos fortes, a melhorar, conhecimentos faltantes."""
import pandas as pd
import streamlit as st

from lib import concurso_atual, db

u = st.session_state["usuario"]
c = concurso_atual.obter()
df = db.relatorios(int(c["id"]), int(u["id"]))

with st.container(key="pagina_relatorios"):
    if df.empty:
        st.markdown(f"### Relatórios — {c['rotulo']}")
        st.info("Ainda não há relatório. Ele sai a cada 5 dias, a partir do 5º dia de questões respondidas "
                "neste concurso.")
    else:
        local = lambda t: pd.Timestamp(t).tz_convert("America/Bahia")
        rotulos = [f"{local(r.periodo_inicio):%d/%m} a {local(r.periodo_fim):%d/%m/%Y} · {int(r.respostas)} questões"
                   for r in df.itertuples()]
        i = st.selectbox("Relatório", range(len(rotulos)), format_func=lambda k: rotulos[k],
                         label_visibility="collapsed")
        texto = df.iloc[i]["conteudo"].replace("<!-- leitura -->", "_Sem comentário nesta edição._")
        st.markdown(texto)
