"""Estudo Reverso — o painel de sempre, agora com os dados no Supabase."""
import hmac
from pathlib import Path

import streamlit as st
import streamlit.components.v1 as components

from lib import db

st.set_page_config(page_title="Estudo Reverso", page_icon="🔁", layout="wide",
                   initial_sidebar_state="collapsed")

CONCURSO = "cgu-2026"

# O painel ocupa a tela inteira: some com o cabeçalho e as margens do Streamlit.
st.markdown("""
<style>
header[data-testid="stHeader"], [data-testid="stToolbar"], [data-testid="stDecoration"],
[data-testid="stSidebar"], [data-testid="collapsedControl"], footer {display: none !important;}
.stMainBlockContainer, .block-container {padding: 0 !important; max-width: 100% !important;}
[data-testid="stAppViewContainer"] > .main, section.main {padding: 0 !important;}
[data-testid="stVerticalBlock"] {gap: 0 !important;}
.stApp {overflow: hidden;}
iframe {display: block; width: 100% !important; height: 100vh !important; height: 100dvh !important; border: 0;}
</style>
""", unsafe_allow_html=True)


def senha_ok() -> bool:
    """Se `app_password` existir nos secrets, pede a senha antes de abrir."""
    try:
        senha = st.secrets.get("app_password")
    except FileNotFoundError:
        senha = None
    if not senha or st.session_state.get("autenticado"):
        return True
    st.markdown("<div style='max-width:360px;margin:15vh auto;padding:0 16px'>", unsafe_allow_html=True)
    with st.form("login"):
        st.markdown("### 🔁 Estudo Reverso")
        digitada = st.text_input("Senha", type="password")
        if st.form_submit_button("Entrar", type="primary"):
            if hmac.compare_digest(digitada, str(senha)):
                st.session_state.autenticado = True
                st.rerun()
            st.error("Senha incorreta.")
    return False


@st.cache_data(ttl=3600, show_spinner=False)
def sincronizar(_marca: int = 0) -> str:
    """Traz do GitHub as rodadas novas (fase de transição). No máximo uma vez por hora."""
    try:
        return db.importar_cgu_questoes()
    except Exception as e:  # GitHub fora do ar etc.: o painel abre com o que já está no banco
        return f"erro: {e}"


if not senha_ok():
    st.stop()

painel = components.declare_component("painel", path=str(Path(__file__).parent / "painel"))
erro = None

# Ação vinda do painel (marcar revisada, atualizar). Cada ação tem um seq único.
acao = st.session_state.get("painel")
if acao and acao.get("seq") != st.session_state.get("ultimo_seq"):
    st.session_state["ultimo_seq"] = acao.get("seq")
    c = db.concurso(CONCURSO)
    try:
        if acao.get("acao") == "revisar" and c:
            db.marcar_revisada(int(c["id"]), str(acao["r"]), int(acao["n"]), bool(acao["marcar"]))
        elif acao.get("acao") == "atualizar":
            sincronizar.clear()
            db.consulta.clear()
            st.session_state["atualizacoes"] = st.session_state.get("atualizacoes", 0) + 1
    except Exception as e:
        erro = f"Não consegui salvar: {e}"

resultado = sincronizar()
c = db.concurso(CONCURSO)
if not c:
    st.error("O concurso ainda não está no banco. " + resultado)
    st.stop()

dados = db.dados_painel(int(c["id"]))
painel(
    dados=dados,
    marcas=db.marcas(int(c["id"])),
    versao=f"{len(dados['hs'])}-{dados['hs'][-1]['rodada'] if dados['hs'] else ''}-{resultado}-{st.session_state.get('atualizacoes', 0)}",
    aviso=("Não consegui buscar no GitHub agora; mostrando o que já está no banco."
           if resultado.startswith("erro") else ""),
    erro=erro,
    key="painel",
    default=None,
)
