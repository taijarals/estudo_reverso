"""Resolver: uma questão por vez, certo / errado / em branco.
A tela é HTML (questoes/index.html), no estilo do painel; aqui só se buscam os dados e se gravam as ações.

Desempenho: cada resposta faz o Streamlit rodar esta página de novo. Para isso ser rápido, a rodada em
andamento (enunciados, gabaritos, explicações) fica guardada na sessão quando é aberta, e a cada resposta
só se gravam as respostas novas, com uma consulta leve. Nada é gerado na hora: tudo já está no banco."""
import json

import streamlit as st

from lib import concurso_atual, db
from lib.componente import questoes

u = st.session_state["usuario"]
uid = int(u["id"])
c = concurso_atual.obter()
cid = int(c["id"])
chave = f"resolver_{c['slug']}"
ch_rod = f"{chave}_rodada"          # rodada em andamento guardada na sessão
erro = None


def _carregar_rodada(rod: dict) -> dict:
    """Busca uma vez os itens da rodada e monta o que vai para a tela (gabarito só se a pessoa escolheu ver)."""
    correcao = rod.get("correcao") or "final"
    tipo = rod.get("tipo") or "ce"
    itens = []
    for r in db.itens_rodada(int(rod["id"])).itertuples():
        it = {"qid": int(r.questao_id), "numero": int(r.numero), "enunciado": r.enunciado, "prova": r.prova,
              "disciplina": r.disciplina, "codigo": r.codigo, "assunto": r.assunto,
              "resposta": r.resposta if isinstance(r.resposta, str) else None, "tipo": r.tipo}
        if r.tipo == "me":
            alts = r.alternativas if isinstance(r.alternativas, list) else json.loads(r.alternativas or "[]")
            # o texto das alternativas sempre vai; a explicação de cada uma só no modo "completa"
            it["alternativas"] = [{"letra": a["letra"], "texto": a["texto"],
                                   **({"explicacao": a.get("explicacao") or ""} if correcao == "completa" else {})}
                                  for a in alts]
        if correcao in ("gabarito", "completa"):
            it["gabarito"] = r.gabarito
        if correcao == "completa":
            it["justificativa"] = r.justificativa if isinstance(r.justificativa, str) else ""
            it["conceitos"] = r.conceitos if isinstance(r.conceitos, list) else json.loads(r.conceitos or "[]")
        itens.append(it)
    return {"id": int(rod["id"]), "codigo": rod["codigo"], "correcao": correcao, "tipo": tipo, "itens": itens}


# ---------- ação vinda da tela (cada uma tem um seq único) ----------
acao = st.session_state.get(chave)
if acao and acao.get("seq") != st.session_state.get(f"{chave}_seq"):
    st.session_state[f"{chave}_seq"] = acao.get("seq")
    try:
        if acao["acao"] == "comecar":
            st.session_state.pop(ch_rod, None)
            db.criar_rodada(uid, cid, int(acao["n"]), acao.get("correcao") or "final", acao.get("tipo") or "ce")
        elif acao["acao"] == "respostas":
            rid = int(acao["rodada"])
            ja = db.respostas_rodada(rid)
            faltam = None
            for r in acao.get("respostas", []):
                q = int(r["qid"])
                if q not in ja:
                    faltam = db.responder(uid, rid, q, r["resp"], r.get("tempo"))
                    ja[q] = r["resp"].upper()
            rod = st.session_state.get(ch_rod)
            if rod and rod["id"] == rid:
                for it in rod["itens"]:
                    it["resposta"] = ja.get(it["qid"], it["resposta"])
                if all(it["resposta"] for it in rod["itens"]):
                    faltam = 0
            if faltam == 0:
                st.session_state["rodada_terminada"] = rid
                st.session_state.pop(ch_rod, None)
        elif acao["acao"] == "nova":
            st.session_state.pop("rodada_terminada", None)
        elif acao["acao"] == "ir":
            st.switch_page("paginas/revisar.py" if acao.get("para") == "revisar" else "paginas/painel.py")
    except Exception as e:
        msg = str(e)
        st.session_state.pop(ch_rod, None)  # na dúvida, relê a rodada do banco
        if "SEM_QUESTOES_PROVA" in msg or "TAMANHO_INVALIDO" in msg:
            erro = "faltam questões novas em alguma disciplina para esse tamanho de rodada. Escolha um tamanho menor."
        elif "TRAVA_REVISAO" not in msg and "SEM_QUESTOES" not in msg:
            erro = msg.splitlines()[0]

# ---------- dados da tela ----------
penaliza = bool(c.get("penaliza_erro", True))
proporcional = c.get("criador_rodada") == "proporcional"
dados = {"modo": "resolver", "rotulo": c["rotulo"], "penaliza": penaliza, "banca": c.get("banca") or "",
         "liquido": proporcional}
rod = st.session_state.get(ch_rod)
if rod:
    # caminho rápido: rodada já carregada nesta sessão, nenhuma consulta extra
    dados.update(tela="rodada", correcao=rod["correcao"], rodada={"id": rod["id"], "codigo": rod["codigo"]},
                 itens=rod["itens"])
elif not db.usa_banco(cid):
    dados["tela"] = "sem_banco"
else:
    sit = db.situacao(cid, uid)
    terminada = st.session_state.get("rodada_terminada")
    if sit["rodada"]:
        rod = _carregar_rodada(sit["rodada"])
        st.session_state[ch_rod] = rod
        dados.update(tela="rodada", correcao=rod["correcao"], rodada={"id": rod["id"], "codigo": rod["codigo"]},
                     itens=rod["itens"])
    elif terminada:
        res = db.resultado_rodada(terminada)
        cont = res["resultado"].value_counts()
        cod = db.ler("select codigo from rodadas where id = %s", (terminada,))
        dados.update(tela="resultado", codigo=cod.iloc[0]["codigo"] if not cod.empty else "Rodada",
                     C=int(cont.get("Certo", 0)), E=int(cont.get("Errado", 0)), B=int(cont.get("Em branco", 0)),
                     lista=[{"numero": int(r.numero), "codigo": r.codigo, "assunto": r.assunto, "resultado": r.resultado}
                            for r in res.itertuples()])
        if proporcional and not res.empty:
            # pontos com o peso da prova real e líquido (certas − erradas) por disciplina
            por = []
            for (ordem, prova, nome, peso), g in res.groupby(["ordem", "prova", "prova_nome", "peso"], sort=True):
                cc = g["resultado"].value_counts()
                C, E, B = int(cc.get("Certo", 0)), int(cc.get("Errado", 0)), int(cc.get("Em branco", 0))
                por.append({"prova": prova, "nome": nome.split(" (")[0], "peso": float(peso), "C": C, "E": E, "B": B,
                            "pontos": C * float(peso), "max": len(g) * float(peso)})
            dados.update(por_prova=por, pontos=sum(x["pontos"] for x in por), pontos_max=sum(x["max"] for x in por))
    else:
        dados.update(tela="escolher", disponiveis=sit["disponiveis"], disponiveis_me=sit.get("disponiveis_me", 0),
                     pendentes=sit["pendentes"], trava=sit["trava"])
        if sit.get("proporcional"):
            dados["proporcional"] = sit["proporcional"]

if erro:
    st.error(f"Não consegui gravar: {erro}")
questoes(dados=dados, key=chave, default=None)
