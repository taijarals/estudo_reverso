"""Revisar: erradas e em branco com gabarito, justificativa e conceitos-chave.
A tela é HTML (questoes/index.html), no estilo do painel; aqui só se buscam os dados e se gravam as ações."""
import json

import streamlit as st

from lib import concurso_atual, db
from lib.componente import questoes

st.session_state.pop("rodada_terminada", None)
u = st.session_state["usuario"]
uid = int(u["id"])
c = concurso_atual.obter()
cid = int(c["id"])
chave = f"revisar_{c['slug']}"
erro = None

df = db.para_revisar(cid, uid, incluir_revisadas=True)

# ---------- ação vinda da tela: a tela manda sempre o estado completo (marcas e contestações) ----------
acao = st.session_state.get(chave)
if acao and acao.get("seq") != st.session_state.get(f"{chave}_seq"):
    st.session_state[f"{chave}_seq"] = acao.get("seq")
    try:
        if acao["acao"] == "sync":
            atual = {int(r.questao_id): bool(r.revisada) for r in df.itertuples()}
            mudou = False
            for qid, marcar in (acao.get("marcas") or {}).items():
                if atual.get(int(qid)) is not None and atual[int(qid)] != bool(marcar):
                    db.marcar_revisada_q(uid, int(qid), bool(marcar))
                    mudou = True
            feitas = st.session_state.setdefault("contestacoes_enviadas", set())
            for ct in acao.get("contestacoes") or []:
                if ct["id"] not in feitas:
                    db.contestar(uid, int(ct["qid"]), ct.get("motivo") or "")
                    feitas.add(ct["id"])
                    mudou = True
            if mudou:
                df = db.para_revisar(cid, uid, incluir_revisadas=True)
        elif acao["acao"] == "ir":
            st.switch_page("paginas/resolver.py" if acao.get("para") == "resolver" else "paginas/painel.py")
    except Exception as e:
        erro = str(e).splitlines()[0]

sit = db.situacao(cid, uid) if db.usa_banco(cid) else None


def _conceitos(v):
    return v if isinstance(v, list) else json.loads(v or "[]")


dados = {
    "modo": "revisar", "rotulo": c["rotulo"], "nome": c.get("nome") or "", "cargo": c.get("cargo") or "",
    "banca": c.get("banca") or "", "penaliza": bool(c.get("penaliza_erro", True)), "trava": sit["trava"] if sit else None,
    "provas": [{"codigo": p["codigo"], "nome": p["nome"]} for p in db.config_concurso(c)["provas"]],
    "itens": [{
        "qid": int(r.questao_id), "rodada": r.rodada, "numero": int(r.numero), "codigo": r.codigo,
        "assunto": r.assunto, "prova": r.prova, "disciplina": r.disciplina, "subitem": r.subitem if isinstance(r.subitem, str) else None,
        "enunciado": r.enunciado, "gabarito": r.gabarito, "resposta": r.resposta, "resultado": r.resultado,
        "justificativa": r.justificativa if isinstance(r.justificativa, str) else "",
        "conceitos": _conceitos(r.conceitos), "revisada": bool(r.revisada), "status": r.questao_status,
        "tipo": r.tipo, "alternativas": _conceitos(r.alternativas),
    } for r in df.itertuples()],
}
if erro:
    st.error(f"Não consegui gravar: {erro}")
questoes(dados=dados, key=chave, default=None)
