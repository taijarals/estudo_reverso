"""Resolver: uma questão por vez, certo / errado / em branco. O gabarito só aparece na revisão.
A tela é HTML (questoes/index.html), no estilo do painel; aqui só se buscam os dados e se gravam as ações."""
import json

import streamlit as st

from lib import concurso_atual, db
from lib.componente import questoes

u = st.session_state["usuario"]
uid = int(u["id"])
c = concurso_atual.obter()
cid = int(c["id"])
chave = f"resolver_{c['slug']}"
erro = None

# ---------- ação vinda da tela (cada uma tem um seq único) ----------
acao = st.session_state.get(chave)
if acao and acao.get("seq") != st.session_state.get(f"{chave}_seq"):
    st.session_state[f"{chave}_seq"] = acao.get("seq")
    try:
        if acao["acao"] == "comecar":
            db.criar_rodada(uid, cid, int(acao["n"]), acao.get("correcao") or "final")
        elif acao["acao"] == "respostas":
            rid = int(acao["rodada"])
            ja = db.itens_rodada(rid)
            ja = set(ja.loc[ja["resposta"].notna(), "questao_id"].astype(int))
            faltam = None
            for r in acao.get("respostas", []):
                if int(r["qid"]) not in ja:
                    faltam = db.responder(uid, rid, int(r["qid"]), r["resp"], r.get("tempo"))
            if faltam == 0:
                st.session_state["rodada_terminada"] = rid
        elif acao["acao"] == "nova":
            st.session_state.pop("rodada_terminada", None)
        elif acao["acao"] == "ir":
            st.switch_page("paginas/revisar.py" if acao.get("para") == "revisar" else "paginas/painel.py")
    except Exception as e:
        msg = str(e)
        if "TRAVA_REVISAO" not in msg and "SEM_QUESTOES" not in msg:
            erro = msg.splitlines()[0]

# ---------- dados da tela ----------
dados = {"modo": "resolver", "rotulo": c["rotulo"]}
if not db.usa_banco(cid):
    dados["tela"] = "sem_banco"
else:
    sit = db.situacao(cid, uid)
    rod = sit["rodada"]
    terminada = st.session_state.get("rodada_terminada")
    if rod:
        itens = db.itens_rodada(int(rod["id"]))
        correcao = rod.get("correcao") or "final"

        def item(r):
            it = {"qid": int(r.questao_id), "numero": int(r.numero), "enunciado": r.enunciado, "prova": r.prova,
                  "disciplina": r.disciplina, "codigo": r.codigo, "assunto": r.assunto,
                  "resposta": r.resposta if isinstance(r.resposta, str) else None}
            # o gabarito só vai para a tela se a pessoa escolheu ver a correção durante a rodada
            if correcao in ("gabarito", "completa"):
                it["gabarito"] = r.gabarito
            if correcao == "completa":
                it["justificativa"] = r.justificativa if isinstance(r.justificativa, str) else ""
                it["conceitos"] = r.conceitos if isinstance(r.conceitos, list) else json.loads(r.conceitos or "[]")
            return it

        dados.update(tela="rodada", correcao=correcao, rodada={"id": int(rod["id"]), "codigo": rod["codigo"]},
                     itens=[item(r) for r in itens.itertuples()])
    elif terminada:
        res = db.resultado_rodada(terminada)
        cont = res["resultado"].value_counts()
        cod = db.ler("select codigo from rodadas where id = %s", (terminada,))
        dados.update(tela="resultado", codigo=cod.iloc[0]["codigo"] if not cod.empty else "Rodada",
                     C=int(cont.get("Certo", 0)), E=int(cont.get("Errado", 0)), B=int(cont.get("Em branco", 0)),
                     lista=[{"numero": int(r.numero), "codigo": r.codigo, "assunto": r.assunto, "resultado": r.resultado}
                            for r in res.itertuples()])
    else:
        dados.update(tela="escolher", disponiveis=sit["disponiveis"], pendentes=sit["pendentes"], trava=sit["trava"])

if erro:
    st.error(f"Não consegui gravar: {erro}")
questoes(dados=dados, key=chave, default=None)
