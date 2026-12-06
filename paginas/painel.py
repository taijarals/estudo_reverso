import pandas as pd
import plotly.graph_objects as go
import streamlit as st

from lib import db, ui

c = ui.concurso_atual()
q = db.questoes(c["id"])
prio = db.prioridades(c["id"])
provas = db.provas(c["id"])

st.title("📊 Painel")
if q.empty:
    st.info("Ainda não há questões respondidas neste concurso.")
    st.stop()

ultima = q.sort_values("rodada").iloc[-1]
datas = q["data"].dropna()
st.caption(
    f"{c['nome']} · {len(q)} questões em {q['rodada'].nunique()} rodadas · "
    f"última: {ultima['rodada']}"
    + (f" ({datas.max():%d/%m/%Y})" if not datas.empty else "")
)

# ---------- Números gerais ----------
cont = q["resultado"].value_counts()
C, E, B = (int(cont.get(k, 0)) for k in ("Certo", "Errado", "Em branco"))
n = C + E + B

por_prova = []
proj_total = 0.0
for _, p in provas.iterrows():
    qp = q[q["prova"] == p["codigo"]]["resultado"].value_counts()
    pc, pe, pb = (int(qp.get(k, 0)) for k in ("Certo", "Errado", "Em branco"))
    pn = pc + pe + pb
    liq = (pc - pe) / pn if pn else None
    proj = liq * p["itens"] * float(p["peso"]) if liq is not None else None
    proj_total += proj or 0
    maximo = p["itens"] * float(p["peso"])
    if proj is None:
        situacao = "⚪ Sem questões"
    elif p["minimo"] is not None and proj < float(p["minimo"]):
        situacao = "🔴 Abaixo do mínimo"
    else:
        situacao = "🟢 Acima do mínimo"
    por_prova.append({
        "Prova": p["codigo"], "Projeção": "—" if proj is None else f"{proj:.1f} de {maximo:.0f}",
        "Mínimo": "—" if p["minimo"] is None else f"{float(p['minimo']):.0f}", "Situação": situacao,
        "Líquido": ui.pct(liq), "Questões": pn, "C / E / B": f"{pc} / {pe} / {pb}", "Nome": p["nome"],
    })

pendentes = int(prio["pendentes"].sum())
a_revisar = pendentes + int(prio["revisadas"].sum())
total_max = float(c["pontos_total"] or 0)
minimo_total = float(c["minimo_total"] or 0)

k1, k2, k3, k4 = st.columns(4)
k1.metric("Aproveitamento líquido", ui.pct((C - E) / n), help="(certas − erradas) ÷ questões. Um erro anula um acerto.")
k2.metric("Precisão nas respondidas", ui.pct(C / (C + E) if C + E else None), help="certas ÷ (certas + erradas)")
k3.metric(
    "Projeção na objetiva", f"{proj_total:.0f}" + (f" de {total_max:.0f}" if total_max else ""),
    delta=f"{proj_total - minimo_total:+.0f} sobre o mínimo" if minimo_total else None,
    help="Líquido de cada prova × itens × peso, somado.",
)
k4.metric("Revisão pendente", f"{pendentes}", help=f"Erradas e em branco ainda não revisadas, de {a_revisar}.")

st.dataframe(pd.DataFrame(por_prova), hide_index=True, width="stretch")

# ---------- Evolução por rodada ----------
st.subheader("Evolução por rodada")
ev = (q.assign(v=q["resultado"].map({"Certo": 1, "Errado": -1, "Em branco": 0}))
        .groupby("rodada").agg(liq=("v", "mean"), n=("v", "size")).reset_index())
fig = go.Figure(go.Scatter(
    x=ev["rodada"], y=ev["liq"] * 100, mode="lines+markers",
    line=dict(width=2, color="#257de0"), marker=dict(size=8, color="#257de0"),
    customdata=ev["n"], hovertemplate="%{x}: %{y:.0f}% líquido<br>%{customdata} questões<extra></extra>",
))
fig.add_hline(y=0, line_width=1, line_color="#999999")
fig.update_layout(
    height=260, margin=dict(l=0, r=0, t=10, b=0), showlegend=False, hovermode="x",
    yaxis=dict(title="Líquido (%)", ticksuffix="%", gridcolor="rgba(128,128,128,0.15)", zeroline=False),
    xaxis=dict(showgrid=False), plot_bgcolor="rgba(0,0,0,0)", paper_bgcolor="rgba(0,0,0,0)",
)
st.plotly_chart(fig, width="stretch", config={"displayModeBar": False})

# ---------- Prioridades ----------
st.subheader("Prioridade por assunto")
st.caption("Pontos em jogo = quanto o assunto ainda pode render na prova. Toque numa linha para revisar o assunto.")

filtro = st.pills("Prova", provas["codigo"].tolist(), selection_mode="multi", key="filtro_prova")
tab = prio if not filtro else prio[prio["prova"].isin(filtro)]
tab = tab.reset_index(drop=True)
vis = pd.DataFrame({
    "#": range(1, len(tab) + 1),
    "Assunto": tab["codigo"] + " · " + tab["assunto"],
    "Status": tab["status"].map(ui.STATUS),
    "Pts em jogo": tab["pontos_em_jogo"].astype(float),
    "A revisar": tab["pendentes"],
    "Q": tab["questoes"],
    "C / E / B": tab["certas"].astype(str) + " / " + tab["erradas"].astype(str) + " / " + tab["brancos"].astype(str),
    "Líquido": tab["liquido"].map(lambda x: ui.pct(float(x)) if x is not None else "—"),
    "Subitens": tab["subitens_cobertos"].astype(str) + "/" + tab["subitens_total"].astype(str),
    "Última": tab["ultima_rodada"].fillna("—"),
})
sel = st.dataframe(
    vis, hide_index=True, width="stretch", on_select="rerun", selection_mode="single-row",
    column_config={
        "Pts em jogo": st.column_config.ProgressColumn(
            format="%.1f", min_value=0, max_value=float(prio["pontos_em_jogo"].max())),
        "Assunto": st.column_config.TextColumn(width="medium"),
    },
)
if sel.selection.rows:
    st.session_state["assunto_sel"] = tab.iloc[sel.selection.rows[0]]["codigo"]
    st.switch_page("paginas/revisao.py")
