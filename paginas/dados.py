import pandas as pd
import streamlit as st

from lib import db, ui

c = ui.concurso_atual()
st.title("🔄 Dados")

rod = db.consulta(
    "select r.codigo as rodada, r.data, r.modalidade, r.origem, count(v.questao_id) as questoes, "
    "avg(case v.resultado when 'Certo' then 1 when 'Errado' then -1 else 0 end) as liquido "
    "from rodadas r left join v_questoes v on v.rodada_id = r.id and v.resultado is not null "
    "where r.concurso_id = %s group by r.id order by r.codigo desc", (c["id"],))

if c["slug"] == "cgu-2026":
    st.markdown(
        "Enquanto as rodadas forem feitas no chat e salvas como planilha no repositório "
        "[`taijarals/cgu_questoes`](https://github.com/taijarals/cgu_questoes), este botão traz as "
        "rodadas novas, o edital e as frases para o banco. Pode clicar quantas vezes quiser: "
        "nada é duplicado e as marcações de revisão são mantidas."
    )
    if st.button("Atualizar do GitHub", type="primary"):
        with st.spinner("Buscando no GitHub..."):
            try:
                st.success(f"Atualizado: {db.importar_cgu_questoes()}.")
            except Exception as e:  # mostra o motivo sem derrubar a página
                st.error(f"Não foi possível atualizar: {e}")

st.subheader("Rodadas")
st.dataframe(
    pd.DataFrame({
        "Rodada": rod["rodada"],
        "Data": rod["data"].map(lambda d: d.strftime("%d/%m/%Y") if pd.notna(d) else "—"),
        "Modalidade": rod["modalidade"].fillna("—"),
        "Origem": rod["origem"],
        "Questões": rod["questoes"],
        "Líquido": rod["liquido"].map(lambda x: ui.pct(float(x)) if x is not None else "—"),
    }),
    hide_index=True, width="stretch",
)

if st.button("Recarregar dados da tela"):
    db.consulta.clear()
    st.rerun()
