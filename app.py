"""Estudo Reverso — o painel de sempre, com login Google e dados de cada usuário."""
import streamlit as st

from lib import acesso

st.set_page_config(page_title="Estudo Reverso", page_icon="🔁", layout="wide",
                   initial_sidebar_state="collapsed")

# O painel ocupa a tela inteira: some com o cabeçalho e as margens do Streamlit.
st.markdown("""
<style>
header[data-testid="stHeader"], [data-testid="stToolbar"], [data-testid="stDecoration"],
[data-testid="stSidebar"], [data-testid="collapsedControl"], footer {display: none !important;}
.stMainBlockContainer, .block-container {padding: 0 !important; max-width: 100% !important;}
[data-testid="stAppViewContainer"] > .main, section.main {padding: 0 !important;}
[data-testid="stVerticalBlock"] {gap: 0 !important;}
iframe {display: block; width: 100% !important; border: 0;}
.st-key-barra {padding: 6px clamp(16px, 4vw, 64px); border-bottom: 1px solid rgba(128,128,128,.2);
               min-height: 40px;}
.st-key-barra p, .st-key-barra a, .st-key-barra a span, .st-key-barra button p {font-size: 13px !important; margin: 0 !important;}
.st-key-tela_acesso {max-width: 420px; margin: 14vh auto 0; padding: 0 20px;}
.st-key-tela_acesso [data-testid="stVerticalBlock"] {gap: 12px !important;}
.st-key-pagina_usuarios {max-width: 880px; margin: 0 auto; padding: 24px 20px 48px;}
.st-key-pagina_usuarios [data-testid="stVerticalBlock"] {gap: 14px !important;}
</style>
""", unsafe_allow_html=True)

usuario = acesso.exigir_usuario()
st.session_state["usuario"] = usuario

pg_painel = st.Page("paginas/painel.py", title="Painel", default=True)
pg_usuarios = st.Page("paginas/usuarios.py", title="Usuários", url_path="usuarios")
paginas = [pg_painel] + ([pg_usuarios] if usuario.get("admin") else [])
nav = st.navigation(paginas, position="hidden")

no_painel = nav.title == "Painel"
acesso.barra(usuario,
             pagina_usuarios=pg_usuarios if no_painel else None,
             pagina_painel=None if no_painel else pg_painel)
nav.run()
