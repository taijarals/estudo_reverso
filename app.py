"""Estudo Reverso — o painel de sempre, com login (Supabase Auth) e dados de cada usuário."""
import streamlit as st

from lib import acesso

st.set_page_config(page_title="Estudo Reverso", page_icon="🔁", layout="wide",
                   initial_sidebar_state="collapsed")

# O painel ocupa a tela inteira: some com o cabeçalho e as margens do Streamlit.
st.markdown("""
<link href="https://fonts.googleapis.com/css2?family=Archivo:wdth,wght@100..125,400..800&display=swap" rel="stylesheet">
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
.st-key-pagina_concursos {max-width: 980px; margin: 0 auto; padding: 8vh clamp(16px, 4vw, 64px) 64px;
  font-family: Archivo, system-ui, sans-serif;}
.er-kicker {font-size: 14px; color: #6b6b6b; margin: 0 0 8px;}
.er-h1 {font-variation-settings: "wdth" 112; font-weight: 800; font-size: clamp(30px, 4.6vw, 50px);
  line-height: 1.05; letter-spacing: -.02em; margin: 0 0 32px; color: #0b0b0b;}
.st-key-grade_concursos {flex-wrap: wrap !important;}
[class*="st-key-cartao_"] {flex: 1 1 200px; min-width: 0; max-width: 100%;}
@media (max-width: 560px) {
  [class*="st-key-cartao_"] {flex: 1 1 calc(50% - 12px);}
  [class*="st-key-abrir_"] button {min-height: 96px; padding: 12px;}
  [class*="st-key-abrir_"] button p {font-size: 19px !important;}
}
[class*="st-key-abrir_"] button {min-height: 120px; border-radius: 0; border: 2px solid #0b0b0b;
  background: #fff; color: #0b0b0b; justify-content: flex-start; align-items: flex-end; padding: 16px 18px;
  border-top-width: 10px;}
[class*="st-key-abrir_"] button p {font-family: Archivo, system-ui, sans-serif; font-weight: 800;
  font-variation-settings: "wdth" 112; font-size: 26px; letter-spacing: -.01em;}
[class*="st-key-abrir_"] button:hover {background: #0b0b0b; color: #fff; border-color: #0b0b0b;}
[class*="st-key-abrir_"] button:hover p {color: #fff;}
.er-resumo {font-family: Archivo, system-ui, sans-serif; font-size: 13px; color: #6b6b6b; margin: 8px 2px 0;}
@media (max-width: 560px) {.er-quem {display: none;}}
.st-key-pagina_resolver, .st-key-pagina_revisar {max-width: 760px; margin: 0 auto; padding: 5vh 20px 64px;
  font-family: Archivo, system-ui, sans-serif;}
.st-key-pagina_resolver [data-testid="stVerticalBlock"], .st-key-pagina_revisar [data-testid="stVerticalBlock"] {gap: 14px !important;}
.er-h2 {font-variation-settings: "wdth" 112; font-weight: 800; font-size: clamp(26px, 4vw, 38px); line-height: 1.1;
  letter-spacing: -.02em; margin: 0 0 6px; color: #0b0b0b;}
.er-lede {font-size: 15px; color: #444; margin: 0 0 6px; line-height: 1.5;}
.er-enunciado {font-size: 19px; line-height: 1.6; color: #0b0b0b; margin: 6px 0 0;}
.er-enunciado-p {font-size: 16px; line-height: 1.55; color: #0b0b0b; margin: 4px 0;}
.er-pergunta {font-size: 14px; color: #6b6b6b; margin: 4px 0 0;}
.st-key-pos_rodada a {font-weight: 700;}
.er-res {font-size: 14px; margin: 0;} .er-res-e {color: #e4002b;} .er-res-b {color: #6b6b6b;}
.st-key-botoes_resposta button {min-height: 64px; border-radius: 0; border: 2px solid #0b0b0b; background: #fff;}
.st-key-botoes_resposta button p {font-family: Archivo, system-ui, sans-serif; font-weight: 800; font-size: 18px;}
.st-key-botoes_resposta button:hover {background: #0b0b0b;} .st-key-botoes_resposta button:hover p {color: #fff;}
.st-key-pagina_usuarios {max-width: 880px; margin: 0 auto; padding: 24px 20px 48px;}
.st-key-pagina_usuarios [data-testid="stVerticalBlock"] {gap: 14px !important;}
</style>
""", unsafe_allow_html=True)

# A navegação vem antes do login para o endereço (ex.: /painel?c=cgu-2026) sobreviver à tela de login.
pg_concursos = st.Page("paginas/concursos.py", title="Concursos", default=True)
pg_painel = st.Page("paginas/painel.py", title="Painel", url_path="painel")
pg_resolver = st.Page("paginas/resolver.py", title="Resolver", url_path="resolver")
pg_revisar = st.Page("paginas/revisar.py", title="Revisar", url_path="revisar")
pg_usuarios = st.Page("paginas/usuarios.py", title="Usuários", url_path="usuarios")  # a página confere se é admin
nav = st.navigation([pg_concursos, pg_painel, pg_resolver, pg_revisar, pg_usuarios], position="hidden")

usuario = acesso.exigir_usuario()
st.session_state["usuario"] = usuario

if nav.title in ("Painel", "Resolver", "Revisar"):
    from lib import db
    _slug = st.query_params.get("c") or st.session_state.get("concurso")
    _c = db.concurso(_slug) if _slug else None
    st.session_state["concurso_rotulo"] = _c["rotulo"] if _c else None
    st.session_state["concurso_banco"] = bool(_c and db.usa_banco(int(_c["id"])))

acesso.barra(usuario, atual=nav.title, pg_concursos=pg_concursos, pg_usuarios=pg_usuarios,
             paginas_concurso={"Painel": pg_painel, "Resolver": pg_resolver, "Revisar": pg_revisar})
nav.run()
