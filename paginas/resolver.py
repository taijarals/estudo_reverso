"""Resolver: uma questão por vez, certo / errado / em branco. O gabarito só aparece na revisão."""
import html
import time

import streamlit as st

from lib import concurso_atual, db

u = st.session_state["usuario"]
uid = int(u["id"])
c = concurso_atual.obter()
cid = int(c["id"])

with st.container(key="pagina_resolver"):
    if not db.usa_banco(cid):
        st.html("<p class='er-kicker'>Resolver</p><h1 class='er-h2'>Este concurso ainda não usa o banco de questões</h1>")
        st.write("As rodadas deste concurso continuam entrando pelo caminho de antes.")
        st.stop()

    sit = db.situacao(cid, uid)
    rod = sit["rodada"]

    # ---------- resultado da rodada que acabou de terminar ----------
    terminada = st.session_state.get("rodada_terminada")
    if terminada and not rod:
        res = db.resultado_rodada(terminada)
        cont = res["resultado"].value_counts()
        C, E, B = (int(cont.get(k, 0)) for k in ("Certo", "Errado", "Em branco"))
        n = max(C + E + B, 1)
        st.html(f"<p class='er-kicker'>{html.escape(c['rotulo'])} · rodada concluída</p>"
                f"<h1 class='er-h2'>{C} certas, {E} erradas, {B} em branco</h1>"
                f"<p class='er-lede'>Aproveitamento líquido de {(C - E) / n * 100:.0f}%. "
                f"{'O gabarito e a explicação de cada erro estão na revisão.' if E + B else 'Nenhuma questão para revisar.'}</p>")
        with st.container(horizontal=True, gap="medium", key="pos_rodada"):
            if E + B:
                st.page_link("paginas/revisar.py", label="Revisar agora →")
            st.page_link("paginas/painel.py", label="Ver o painel")
            st.button("Nova rodada", type="tertiary", on_click=lambda: st.session_state.pop("rodada_terminada", None))
        st.stop()

    # ---------- sem rodada em andamento: escolher o tamanho ----------
    if not rod:
        travado = sit["pendentes"] >= sit["trava"]
        st.html(f"<p class='er-kicker'>{html.escape(c['rotulo'])} · resolver</p>"
                f"<h1 class='er-h2'>Nova rodada</h1>"
                f"<p class='er-lede'>{sit['disponiveis']} questões novas para você no banco · "
                f"{sit['pendentes']} erradas ou em branco esperando revisão (limite {sit['trava']}).</p>")
        if travado:
            st.warning(f"Você tem {sit['pendentes']} questões para revisar. Para liberar questões novas, "
                       f"revise até ficar abaixo de {sit['trava']}.")
            if st.button("Ir para a revisão", type="primary", width="stretch"):
                st.switch_page("paginas/revisar.py")
            st.stop()
        if sit["disponiveis"] == 0:
            st.info("Não há questões novas no banco agora. Novas questões são cadastradas todos os dias.")
            st.stop()
        opcoes = [n for n in (10, 20, 50) if n <= sit["disponiveis"]] or [sit["disponiveis"]]
        tamanho = st.segmented_control("Quantas questões?", opcoes, default=min(20, opcoes[-1]) if 20 in opcoes else opcoes[-1],
                                       key="tamanho_rodada")
        if st.button("Começar rodada", type="primary", width="stretch", disabled=not tamanho):
            try:
                db.criar_rodada(uid, cid, int(tamanho))
            except Exception as e:
                msg = str(e)
                if "TRAVA_REVISAO" in msg:
                    st.warning("Há revisão pendente demais. Revise antes de começar outra rodada.")
                elif "SEM_QUESTOES" in msg:
                    st.info("Não há questões novas no banco agora.")
                else:
                    st.error(f"Não consegui montar a rodada: {msg.splitlines()[0]}")
                st.stop()
            st.rerun()
        st.stop()

    # ---------- rodada em andamento: próxima questão sem resposta ----------
    itens = db.itens_rodada(int(rod["id"]))
    pendentes = itens[itens["resposta"].isna()]
    if pendentes.empty:
        st.session_state["rodada_terminada"] = int(rod["id"])
        st.rerun()
    q = pendentes.iloc[0]
    total = len(itens)
    feitas = total - len(pendentes)
    chave_tempo = f"inicio_{q['questao_id']}"
    st.session_state.setdefault(chave_tempo, time.time())

    st.progress(feitas / total, text=f"{rod['codigo']} · questão {feitas + 1} de {total}")
    st.html(f"<p class='er-kicker'>{html.escape(q['codigo'])} · {html.escape(q['disciplina'])} · "
            f"{html.escape(q['assunto'])}</p>"
            f"<p class='er-enunciado'>{html.escape(q['enunciado'])}</p>"
            f"<p class='er-pergunta'>Certo, errado ou em branco?</p>")

    def marcar(resp: str):
        tempo = int(time.time() - st.session_state.pop(chave_tempo, time.time()))
        faltam = db.responder(uid, int(rod["id"]), int(q["questao_id"]), resp, tempo)
        if faltam == 0:
            st.session_state["rodada_terminada"] = int(rod["id"])

    with st.container(key="botoes_resposta", horizontal=True, gap="small"):
        st.button("Certo", key="resp_C", on_click=marcar, args=("C",), width="stretch")
        st.button("Errado", key="resp_E", on_click=marcar, args=("E",), width="stretch")
        st.button("Em branco", key="resp_B", on_click=marcar, args=("B",), width="stretch")
