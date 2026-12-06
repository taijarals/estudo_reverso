"""Peças visuais e regras comuns às páginas."""
from __future__ import annotations

import datetime as dt
import hmac

import streamlit as st

from lib import db

# Status do assunto: sempre ícone + rótulo, nunca só cor.
STATUS = {
    "Crítico": "🔴 Crítico",
    "Atenção": "🟠 Atenção",
    "Bom": "🟢 Bom",
    "Não treinado": "⚪ Não treinado",
}
RESULTADO = {"Certo": "✅ Certo", "Errado": "❌ Errado", "Em branco": "⬜ Em branco"}
RESPOSTA = {"C": "Certo", "E": "Errado", "B": "Em branco"}


def senha_ok() -> bool:
    """Senha simples opcional: se `app_password` existir nos secrets, pede antes de abrir."""
    try:
        senha = st.secrets.get("app_password")
    except FileNotFoundError:
        senha = None
    if not senha or st.session_state.get("autenticado"):
        return True
    st.title("🔁 Estudo Reverso")
    with st.form("login"):
        digitada = st.text_input("Senha", type="password")
        if st.form_submit_button("Entrar", type="primary"):
            if hmac.compare_digest(digitada, str(senha)):
                st.session_state.autenticado = True
                st.rerun()
            st.error("Senha incorreta.")
    return False


def concurso_atual() -> dict:
    """Seletor de concurso na barra lateral; devolve o concurso escolhido."""
    df = db.concursos()
    if df.empty:
        st.warning("Nenhum concurso cadastrado. Vá em **Dados** e importe.")
        st.stop()
    nomes = df["nome"].tolist()
    if len(nomes) > 1:
        escolhido = st.sidebar.selectbox("Concurso", nomes, key="concurso")
    else:
        escolhido = nomes[0]
    c = df[df["nome"] == escolhido].iloc[0].to_dict()
    if c.get("data_prova"):
        faltam = (c["data_prova"] - dt.date.today()).days
        if faltam >= 0:
            st.sidebar.caption(f"📅 Prova em {c['data_prova']:%d/%m/%Y} · faltam **{faltam}** dias")
    return c


def pct(x) -> str:
    return "—" if x is None or x != x else f"{x * 100:.0f}%"


def txt(v) -> str:
    """Texto limpo: vazio para None/NaN."""
    if v is None or (isinstance(v, float) and v != v):
        return ""
    return str(v).strip()
