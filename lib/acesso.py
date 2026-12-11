"""Login com Google (st.login) e lista de e-mails autorizados (tabela usuarios)."""
from __future__ import annotations

import streamlit as st

from lib import db


def _secrets() -> dict:
    try:
        return st.secrets
    except Exception:
        return {}


def _valor(chave: str):
    """Lê uma chave dos secrets no topo ou, por engano comum de TOML, dentro de [database]/[auth]."""
    s = _secrets()
    if chave in s:
        return s[chave]
    for secao in ("database", "auth"):
        if secao in s and hasattr(s[secao], "get") and s[secao].get(chave):
            return s[secao].get(chave)
    return None


def login_configurado() -> bool:
    return "auth" in _secrets()


def _email_logado() -> str | None:
    if not login_configurado():
        # Só para rodar no computador, sem Google: dev_email = "voce@gmail.com" nos secrets locais.
        dev = _valor("dev_email")
        return str(dev).lower() if dev else None
    if not st.user.is_logged_in:
        return None
    if st.user.get("email_verified") is False:
        return None
    email = st.user.get("email")
    return str(email).lower() if email else None


def _tela(titulo: str, texto: str, botao_google: bool = False, botao_sair: bool = False):
    with st.container(key="tela_acesso"):
        st.markdown(f"## 🔁 Estudo Reverso\n\n**{titulo}**\n\n{texto}")
        if botao_google:
            st.button("Entrar com Google", type="primary", on_click=st.login, width="stretch")
        if botao_sair and login_configurado():
            st.button("Sair e entrar com outra conta", on_click=st.logout, width="stretch")
    st.stop()


def exigir_usuario() -> dict:
    """Devolve o usuário logado e autorizado, ou mostra a tela de login e para."""
    if not login_configurado() and not _valor("dev_email"):
        _tela("Login não configurado.",
              "Falta o bloco `[auth]` nos *secrets* do Streamlit (veja o README).")

    email = _email_logado()
    if not email:
        _tela("Entre para ver o seu painel.",
              "O acesso é só para quem foi autorizado.", botao_google=True)

    u = db.usuario_por_email(email)
    admin_email = str(_valor("admin_email") or "").strip().lower()
    if u is None and admin_email and email == admin_email:
        u = db.reivindicar_admin(email)

    if u is None or not u["ativo"]:
        _tela("Este e-mail não tem acesso.",
              f"Você entrou como **{email}**. Peça a quem administra o Estudo Reverso para liberar "
              "este e-mail.", botao_sair=True)

    if st.session_state.get("acesso_registrado") != u["id"]:
        db.registrar_acesso(int(u["id"]))
        st.session_state["acesso_registrado"] = u["id"]
    return u


def barra(u: dict, pagina_usuarios=None, pagina_painel=None):
    """Faixa fina no topo: quem está conectado, usuários (admin) e sair."""
    import html
    with st.container(key="barra", horizontal=True, vertical_alignment="center", gap="medium"):
        quem = html.escape(f"{u.get('nome') or ''} · {u['email']}".strip(" ·"))
        st.html(f"<span style='font-size:13px;opacity:.65'>{quem}</span>")
        st.space("stretch")
        if pagina_painel is not None:
            st.page_link(pagina_painel, label="Painel")
        if u.get("admin") and pagina_usuarios is not None:
            st.page_link(pagina_usuarios, label="Usuários")
        if login_configurado():
            st.button("Sair", on_click=st.logout, key="sair", type="tertiary")
