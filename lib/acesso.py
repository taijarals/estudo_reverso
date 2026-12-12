"""Login com e-mail e senha do Supabase Auth e lista de e-mails autorizados (tabela usuarios).

A tela de login roda no navegador (componente em /login, com a biblioteca do Supabase), que guarda
a sessão e renova o token sozinha. O Streamlit recebe o token e confere com o Supabase quem é a
pessoa antes de mostrar qualquer dado.
"""
from __future__ import annotations

import html
import json
import urllib.error
import urllib.request

import streamlit as st

from lib import db
from lib.componente import login


def _secrets():
    try:
        return st.secrets
    except Exception:
        return {}


def _valor(chave: str):
    """Lê uma chave dos secrets no topo ou, por engano comum de TOML, dentro de uma seção."""
    s = _secrets()
    if chave in s:
        return s[chave]
    for secao in ("database", "supabase", "auth"):
        if secao in s and hasattr(s[secao], "get") and s[secao].get(chave):
            return s[secao].get(chave)
    return None


def _config_supabase() -> tuple[str, str] | None:
    s = _secrets()
    sec = s["supabase"] if "supabase" in s else None
    if sec is None:
        return None
    url = sec.get("url")
    chave = sec.get("anon_key") or sec.get("publishable_key")
    if url and chave:
        return str(url).rstrip("/"), str(chave)
    return None


class _FalhaTemporaria(Exception):
    """O servidor de login não respondeu direito (rede, limite, erro 5xx): não é sessão vencida."""


@st.cache_data(ttl=600, show_spinner=False)
def _email_do_token(url: str, chave: str, token: str) -> str | None:
    """Pergunta ao Supabase a quem pertence o token. Token inválido ou vencido devolve None;
    falha de rede ou do servidor levanta _FalhaTemporaria (e não fica em cache)."""
    req = urllib.request.Request(f"{url}/auth/v1/user",
                                 headers={"apikey": chave, "Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            dados = json.load(r)
    except urllib.error.HTTPError as e:
        if e.code in (401, 403):
            return None
        raise _FalhaTemporaria(str(e))
    except Exception as e:
        raise _FalhaTemporaria(str(e))
    email = dados.get("email")
    return str(email).lower() if email else None


def _componente(cfg, estado: str, email: str | None = None, mensagem: str | None = None):
    url, chave = cfg
    return login(url=url, chave=chave, estado=estado, email=email, mensagem=mensagem,
                 sair=st.session_state.get("sair_n", 0), key="login", default=None)


def sair():
    st.session_state["sair_n"] = st.session_state.get("sair_n", 0) + 1
    st.session_state["saindo"] = True


def exigir_usuario() -> dict:
    """Devolve o usuário logado e autorizado, ou mostra a tela de login e para."""
    cfg = _config_supabase()
    if cfg is None:
        dev = _valor("dev_email")  # só para rodar no computador, sem Supabase Auth
        if not dev:
            st.error("Login não configurado: falta o bloco `[supabase]` nos *secrets* (veja o README).")
            st.stop()
        email = str(dev).lower()
    else:
        # O valor do componente some quando se troca de página; guardamos o último token recebido.
        valor = st.session_state.get("login")
        if isinstance(valor, dict):
            if valor.get("token"):
                st.session_state["token"] = valor["token"]
            elif valor.get("seq") != st.session_state.get("token_seq_visto"):
                st.session_state.pop("token", None)  # o navegador avisou que saiu
            st.session_state["token_seq_visto"] = valor.get("seq")
        token = st.session_state.get("token")
        if st.session_state.get("saindo"):
            if token:  # o navegador ainda não confirmou a saída
                _componente(cfg, "login")
                st.stop()
            st.session_state["saindo"] = False
        if not token:
            _componente(cfg, "login")
            st.stop()
        try:
            email = _email_do_token(*cfg, token)
            if email:
                st.session_state["email_validado"] = email
        except _FalhaTemporaria:
            # rede instável no meio de uma rodada não pode derrubar ninguém: vale o último e-mail já
            # confirmado nesta sessão; a conferência volta a ser feita na próxima página
            email = st.session_state.get("email_validado")
            if not email:
                _componente(cfg, "login", mensagem="Não consegui falar com o servidor de login. Tente de novo.")
                st.stop()
        if not email:
            # token vencido (expira a cada hora, ou o celular dormiu): o navegador renova a sessão
            # sozinho e manda o token novo; o formulário só aparece se a renovação falhar
            st.session_state.pop("token", None)
            _componente(cfg, "renovar")
            st.stop()

    u = db.usuario_por_email(email)
    admin_email = str(_valor("admin_email") or "").strip().lower()
    if u is None and admin_email and email == admin_email:
        u = db.reivindicar_admin(email)

    if u is None or not u["ativo"]:
        if cfg is None:
            st.error(f"Este e-mail não tem acesso: {email}")
        else:
            _componente(cfg, "negado", email=email)
        st.stop()

    if cfg is not None:
        # Fica invisível, só para manter a sessão renovada.
        st.html("<style>.st-key-login{position:absolute!important;height:0!important;"
                "overflow:hidden!important;margin:0!important}</style>")
        _componente(cfg, "ok")
    if st.session_state.get("acesso_registrado") != u["id"]:
        db.registrar_acesso(int(u["id"]))
        st.session_state["acesso_registrado"] = u["id"]
    return u


def barra(u: dict, atual: str, pg_concursos=None, pg_usuarios=None, paginas_concurso=None):
    """Faixa fina no topo: concurso aberto, quem está conectado, usuários (admin) e sair."""
    with st.container(key="barra", horizontal=True, vertical_alignment="center", gap="medium"):
        quem = html.escape(f"{u.get('nome') or ''} · {u['email']}".strip(" ·"))
        if atual != "Concursos" and pg_concursos is not None:
            st.page_link(pg_concursos, label="← Concursos")
            rot = st.session_state.get("concurso_rotulo") if atual == "Painel" else None
            if rot:
                st.html(f"<span style='font-size:13px;font-weight:700'>{html.escape(rot)}</span>")
            if paginas_concurso and st.session_state.get("concurso_banco") and atual in paginas_concurso:
                for nome, pg in paginas_concurso.items():
                    if nome == atual:
                        st.html(f"<span style='font-size:13px;text-decoration:underline;text-underline-offset:4px'>"
                                f"{html.escape(nome)}</span>")
                    else:
                        st.page_link(pg, label=nome)
            st.space("stretch")
            st.html(f"<span class='er-quem' style='font-size:13px;opacity:.65'>{quem}</span>")
        else:
            st.html(f"<span class='er-quem' style='font-size:13px;opacity:.65'>{quem}</span>")
            st.space("stretch")
        if u.get("admin") and pg_usuarios is not None and atual != "Usuários":
            st.page_link(pg_usuarios, label="Usuários")
        if _config_supabase() is not None:
            st.button("Sair", on_click=sair, key="sair", type="tertiary")
