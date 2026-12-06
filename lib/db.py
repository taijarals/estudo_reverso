"""Acesso ao banco (Postgres do Supabase, schema estudo_reverso)."""
from __future__ import annotations

import pandas as pd
import psycopg
import streamlit as st

SCHEMA = "estudo_reverso"


def _url() -> str:
    try:
        return st.secrets["database"]["url"]
    except (KeyError, FileNotFoundError):
        st.error(
            "Falta a conexão com o banco. Cadastre `[database] url = \"postgresql://...\"` "
            "nos *secrets* do Streamlit (veja o README)."
        )
        st.stop()


@st.cache_resource(show_spinner=False)
def _conectar() -> psycopg.Connection:
    # prepare_threshold=None: compatível com o pooler do Supabase (modo transaction ou session)
    conn = psycopg.connect(_url(), autocommit=True, prepare_threshold=None)
    conn.execute(f"set search_path to {SCHEMA}, public")
    return conn


def conexao() -> psycopg.Connection:
    conn = _conectar()
    if conn.closed or conn.broken:
        _conectar.clear()
        conn = _conectar()
    return conn


def _executar(sql: str, params=None):
    try:
        return conexao().execute(sql, params)
    except psycopg.OperationalError:
        # conexão caiu (pooler reiniciou, app dormiu etc.): reconecta e tenta de novo uma vez
        _conectar.clear()
        return conexao().execute(sql, params)


@st.cache_data(ttl=300, show_spinner=False)
def consulta(sql: str, params: tuple | None = None) -> pd.DataFrame:
    cur = _executar(sql, params)
    cols = [c.name for c in cur.description]
    return pd.DataFrame(cur.fetchall(), columns=cols)


def escrever(sql: str, params: tuple | None = None):
    """Executa uma escrita e invalida o cache de leitura."""
    cur = _executar(sql, params)
    consulta.clear()
    return cur.fetchone() if cur.description else None


# ---------- consultas do app ----------

def concursos() -> pd.DataFrame:
    return consulta("select id, slug, nome, cargo, banca, data_prova, pontos_total, minimo_total "
                    "from concursos where ativo order by data_prova nulls last, nome")


def provas(concurso_id: int) -> pd.DataFrame:
    return consulta("select id, codigo, nome, itens, peso, minimo from provas "
                    "where concurso_id = %s order by ordem", (concurso_id,))


def questoes(concurso_id: int) -> pd.DataFrame:
    return consulta("select * from v_questoes where concurso_id = %s and resultado is not null "
                    "order by rodada, numero", (concurso_id,))


def prioridades(concurso_id: int) -> pd.DataFrame:
    return consulta("select * from v_prioridades where concurso_id = %s "
                    "order by pontos_em_jogo desc, codigo", (concurso_id,))


def subitens(concurso_id: int) -> pd.DataFrame:
    return consulta("select * from v_subitens where concurso_id = %s order by subitem", (concurso_id,))


def frases(concurso_id: int) -> pd.DataFrame:
    return consulta(
        "select f.id, f.numero, f.texto, va.codigo, va.assunto, va.disciplina, va.prova "
        "from frases f join v_assuntos va on va.assunto_id = f.assunto_id "
        "where va.concurso_id = %s order by va.prova, va.disciplina_codigo, va.ordem, f.numero",
        (concurso_id,))


def marcar_revisada(questao_id: int, revisada: bool) -> None:
    if revisada:
        escrever("insert into revisoes (questao_id) values (%s) on conflict (questao_id) do nothing",
                 (questao_id,))
    else:
        escrever("delete from revisoes where questao_id = %s", (questao_id,))


def importar_cgu_questoes() -> str:
    return escrever("select importar_cgu_questoes()")[0]
