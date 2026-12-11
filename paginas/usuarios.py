"""Quem pode entrar no Estudo Reverso (só para admin)."""
import pandas as pd
import streamlit as st

from lib import db

eu = st.session_state["usuario"]
if not eu.get("admin"):
    st.error("Só quem administra o Estudo Reverso vê esta página.")
    st.stop()

with st.container(key="pagina_usuarios"):
    st.markdown("## Usuários\nSó entra quem estiver nesta lista. A pessoa cria a senha em **Primeiro acesso**, na tela de login. "
                "Cada pessoa vê apenas as próprias rodadas, revisões e frases.")

    with st.form("novo", clear_on_submit=True, border=True):
        st.markdown("**Liberar um e-mail**")
        c1, c2 = st.columns([3, 2])
        email = c1.text_input("E-mail", placeholder="nome@exemplo.com")
        nome = c2.text_input("Nome (opcional)")
        if st.form_submit_button("Liberar acesso", type="primary"):
            email = email.strip().lower()
            if "@" not in email or "." not in email.split("@")[-1]:
                st.error("Digite um e-mail válido.")
            else:
                db.autorizar_usuario(email, nome)
                st.success(f"{email} já pode entrar.")

    df = db.usuarios()
    st.markdown("**Quem tem acesso**")
    st.caption("Desmarque *Ativo* para bloquear alguém sem apagar os dados da pessoa.")
    tabela = pd.DataFrame({
        "id": df["id"],
        "E-mail": df["email"].fillna("(ainda não entrou)"),
        "Nome": df["nome"].fillna(""),
        "Ativo": df["ativo"].astype(bool),
        "Admin": df["admin"].astype(bool),
        "Rodadas": df["rodadas"].astype(int),
        "Último acesso": df["ultimo_acesso"].map(
            lambda d: d.strftime("%d/%m/%Y %H:%M") if pd.notna(d) else "—"),
    })
    editado = st.data_editor(
        tabela, hide_index=True, width="stretch", key="tabela_usuarios",
        disabled=["id", "E-mail", "Rodadas", "Último acesso"],
        column_config={"id": None},
    )
    mudou = editado.compare(tabela) if len(editado) == len(tabela) else None
    if mudou is not None and not mudou.empty:
        if st.button("Salvar alterações", type="primary"):
            for i in mudou.index.unique():
                linha = editado.loc[i]
                if int(linha["id"]) == int(eu["id"]) and (not linha["Ativo"] or not linha["Admin"]):
                    st.error("Você não pode bloquear nem tirar o admin da sua própria conta.")
                    st.stop()
                db.atualizar_usuario(int(linha["id"]), linha["Nome"], bool(linha["Ativo"]), bool(linha["Admin"]))
            st.success("Alterações salvas.")
            st.rerun()
