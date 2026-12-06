"""Estudo Reverso — painel de desempenho e revisão das rodadas de questões."""
import streamlit as st

from lib import ui

st.set_page_config(page_title="Estudo Reverso", page_icon="🔁", layout="wide")

if not ui.senha_ok():
    st.stop()

paginas = st.navigation([
    st.Page("paginas/painel.py", title="Painel", icon="📊", default=True),
    st.Page("paginas/revisao.py", title="Revisão", icon="📝"),
    st.Page("paginas/subitens.py", title="Subitens", icon="🧭"),
    st.Page("paginas/frases.py", title="Frases", icon="🎧"),
    st.Page("paginas/dados.py", title="Dados", icon="🔄"),
])
paginas.run()
