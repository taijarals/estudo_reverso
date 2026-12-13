"""Tela inicial: um botão por concurso, cada um com o próprio painel."""
import datetime as dt
import html

import streamlit as st

from lib import db

u = st.session_state["usuario"]

# Endereço antigo ou favorito com ?c=... abre direto o painel
if st.query_params.get("c") and db.concurso(st.query_params.get("c")):
    st.session_state["concurso"] = st.query_params.get("c")
    st.switch_page("paginas/painel.py")
lista = db.concursos_do_usuario(int(u["id"]))


def abrir(slug: str):
    st.session_state["concurso"] = slug


def resumo(r) -> str:
    partes = []
    if not r.assuntos:
        partes.append("Edital ainda não cadastrado")
    elif not r.rodadas:
        partes.append("Nenhuma rodada ainda")
    else:
        partes.append(f"{int(r.rodadas)} rodada{'s' if r.rodadas != 1 else ''} · {int(r.questoes)} questões")
        if r.liquido is not None and r.liquido == r.liquido:
            partes.append(f"{float(r.liquido) * 100:.0f}% " + ("líquido" if r.penaliza_erro else "de acerto"))
    if r.data_prova is not None and r.data_prova == r.data_prova:
        dias = (r.data_prova - dt.date.today()).days
        if dias > 0:
            partes.append(f"prova em {dias} dia{'s' if dias != 1 else ''}")
        elif dias == 0:
            partes.append("prova hoje")
    return " · ".join(partes)


with st.container(key="pagina_concursos"):
    st.html("<p class='er-kicker'>Estudo Reverso</p><h1 class='er-h1'>Qual painel você quer abrir?</h1>")
    with st.container(key="grade_concursos", horizontal=True, gap="medium"):
        for r in lista.itertuples():
            with st.container(key=f"cartao_{r.slug}", border=False):
                if st.button(r.rotulo, key=f"abrir_{r.slug}", on_click=abrir, args=(r.slug,), width="stretch"):
                    st.query_params["c"] = r.slug
                    st.switch_page("paginas/painel.py")
                st.html(f"<p class='er-resumo'>{html.escape(resumo(r))}</p>")
