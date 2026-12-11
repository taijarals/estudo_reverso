"""Concurso escolhido na tela inicial (ou no endereço ?c=...), compartilhado pelas páginas."""
import streamlit as st

from lib import db


def obter() -> dict:
    slug = st.query_params.get("c") or st.session_state.get("concurso")
    c = db.concurso(slug) if slug else None
    if not c:
        st.switch_page("paginas/concursos.py")
    st.session_state["concurso"] = slug
    st.query_params["c"] = slug
    return c
