"""O painel de sempre (HTML em /painel), com os dados do usuário logado."""
import streamlit as st

from lib import db
from lib.componente import painel

CONCURSO = "cgu-2026"
u = st.session_state["usuario"]
uid = int(u["id"])


@st.cache_data(ttl=3600, show_spinner=False)
def sincronizar(usuario_id: int) -> str:
    """Traz do GitHub as rodadas novas (fase de transição). No máximo uma vez por hora."""
    try:
        return db.importar_cgu_questoes(usuario_id)
    except Exception as e:  # GitHub fora do ar etc.: o painel abre com o que já está no banco
        return f"erro: {e}"


erro = None

# Ação vinda do painel (marcar revisada, atualizar). Cada ação tem um seq único.
acao = st.session_state.get("painel")
if acao and acao.get("seq") != st.session_state.get("ultimo_seq"):
    st.session_state["ultimo_seq"] = acao.get("seq")
    c = db.concurso(CONCURSO)
    try:
        if acao.get("acao") == "revisar" and c:
            db.marcar_revisada(int(c["id"]), uid, str(acao["r"]), int(acao["n"]), bool(acao["marcar"]))
        elif acao.get("acao") == "atualizar":
            sincronizar.clear()
            db.consulta.clear()
            st.session_state["atualizacoes"] = st.session_state.get("atualizacoes", 0) + 1
    except Exception as e:
        erro = f"Não consegui salvar: {e}"

resultado = sincronizar(uid) if u.get("importa_cgu_questoes") else ""
c = db.concurso(CONCURSO)
if not c:
    st.error("O concurso ainda não está no banco. " + resultado)
    st.stop()

dados = db.dados_painel(int(c["id"]), uid)
painel(
    dados=dados,
    marcas=db.marcas(int(c["id"]), uid),
    versao=(f"{uid}-{len(dados['hs'])}-{dados['hs'][-1]['rodada'] if dados['hs'] else ''}"
            f"-{resultado}-{st.session_state.get('atualizacoes', 0)}"),
    aviso=("Não consegui buscar no GitHub agora; mostrando o que já está no banco."
           if resultado.startswith("erro") else ""),
    erro=erro,
    key="painel",
    default=None,
)
