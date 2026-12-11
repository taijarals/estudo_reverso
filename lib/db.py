"""Acesso ao banco (Postgres do Supabase, schema estudo_reverso)."""
from __future__ import annotations

import pandas as pd
import psycopg
import streamlit as st

SCHEMA = "estudo_reverso"


def _url() -> str:
    """Aceita a conexão em qualquer um destes formatos nos secrets:
    [database] url = "...",  DATABASE_URL = "...",  url = "...",  ou [connections.postgresql] url = "..."."""
    try:
        s = st.secrets
        chaves = list(s.keys())
    except Exception:
        s, chaves = {}, []
    candidatos = []
    for secao in ("database", "db", "supabase"):
        if secao in chaves and hasattr(s[secao], "get"):
            candidatos += [s[secao].get("url"), s[secao].get("URL")]
    candidatos += [s.get(k) for k in ("DATABASE_URL", "database_url", "url", "URL", "SUPABASE_DB_URL")
                   if k in chaves]
    if "connections" in chaves and "postgresql" in s["connections"]:
        candidatos.append(s["connections"]["postgresql"].get("url"))
    for c in candidatos:
        if isinstance(c, str) and c.strip().startswith("postgres"):
            return c.strip()
    st.error(
        "Falta a conexão com o banco. Nos *secrets* do Streamlit, cole exatamente:\n\n"
        "```toml\n[database]\nurl = \"postgresql://postgres.SEU_PROJETO:SUA_SENHA@aws-0-us-east-1.pooler.supabase.com:5432/postgres\"\n```"
        + (f"\n\nEncontrei nos secrets apenas: `{', '.join(chaves)}`." if chaves else
           "\n\nOs secrets deste app estão vazios.")
    )
    st.stop()


@st.cache_resource(show_spinner=False)
def _conectar() -> psycopg.Connection:
    # prepare_threshold=None: compatível com o pooler do Supabase (modo transaction ou session)
    url = _url()
    try:
        conn = psycopg.connect(url, autocommit=True, prepare_threshold=None, connect_timeout=15)
    except psycopg.OperationalError as e:
        _erro_conexao(url, e)
    conn.execute(f"set search_path to {SCHEMA}, public")
    return conn


def _erro_conexao(url: str, e: Exception):
    """Mostra o motivo real da falha (sem a senha) e uma dica de correção."""
    import re
    sem_senha = re.sub(r"(://[^:/@]+:)[^@]*@", r"\1•••@", url)
    texto = re.sub(r"password=\S+", "password=•••", str(e)).strip()
    host = re.search(r"@([^:/]+)", url)
    host = host.group(1) if host else ""
    dica = ""
    t = texto.lower()
    if "tenant" in t or "could not translate host" in t or "not known" in t:
        troca = host.replace("aws-0", "aws-1") if "aws-0" in host else host.replace("aws-1", "aws-0")
        dica = f"O endereço do pooler não é o do seu projeto. Troque `{host}` por `{troca}` nos secrets."
    elif "password authentication failed" in t:
        dica = "A senha não confere. Confira a senha nos secrets (sem colchetes)."
    elif "network is unreachable" in t or "db." in host:
        dica = ("A conexão direta (`db.<projeto>.supabase.co`) não funciona no Streamlit Cloud. "
                "Use a do *Session pooler*.")
    st.error(f"Não consegui conectar ao banco.\n\n**Motivo:** `{texto}`\n\n**Conexão usada:** `{sem_senha}`"
             + (f"\n\n**Como resolver:** {dica}" if dica else ""))
    st.stop()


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


# ---------- usuários ----------

def usuario_por_email(email: str) -> dict | None:
    df = consulta("select id, email, nome, admin, ativo, importa_cgu_questoes from usuarios "
                  "where email = %s", (email.lower(),))
    return None if df.empty else df.iloc[0].to_dict()


def reivindicar_admin(email: str) -> dict | None:
    """Primeiro login do dono: grava o e-mail de admin (dos secrets) no usuário admin ainda sem e-mail."""
    escrever("update usuarios set email = %s where id = (select min(id) from usuarios "
             "where admin and email is null) and not exists (select 1 from usuarios where email = %s)",
             (email.lower(), email.lower()))
    return usuario_por_email(email)


def registrar_acesso(usuario_id: int) -> None:
    _executar("update usuarios set ultimo_acesso = now() where id = %s", (usuario_id,))


def usuarios() -> pd.DataFrame:
    return consulta(
        "select u.id, u.email, u.nome, u.admin, u.ativo, u.ultimo_acesso, "
        "(select count(*) from rodadas r where r.usuario_id = u.id) as rodadas "
        "from usuarios u order by u.admin desc, u.nome nulls last, u.email")


def autorizar_usuario(email: str, nome: str | None) -> None:
    escrever("insert into usuarios (email, nome) values (%s, %s) "
             "on conflict (email) do update set ativo = true, nome = coalesce(excluded.nome, usuarios.nome)",
             (email.strip().lower(), (nome or "").strip() or None))


def atualizar_usuario(usuario_id: int, nome: str | None, ativo: bool, admin: bool) -> None:
    escrever("update usuarios set nome = %s, ativo = %s, admin = %s where id = %s",
             ((nome or "").strip() or None, ativo, admin, usuario_id))


# ---------- consultas do painel (sempre filtradas pelo usuário) ----------

def concurso(slug: str) -> dict | None:
    df = consulta("select id, slug, nome, coalesce(rotulo, nome) as rotulo, cargo, banca, data_prova, "
                  "pontos_total, minimo_total from concursos where slug = %s and ativo", (slug,))
    return None if df.empty else df.iloc[0].to_dict()


def concursos_do_usuario(usuario_id: int) -> pd.DataFrame:
    """Concursos ativos, com um resumo do desempenho da pessoa em cada um."""
    return consulta(
        "select c.slug, coalesce(c.rotulo, c.nome) as rotulo, c.nome, c.cargo, c.data_prova, "
        "(select count(*) from v_assuntos a where a.concurso_id = c.id) as assuntos, "
        "(select count(distinct r.id) from rodadas r where r.concurso_id = c.id and r.usuario_id = %s) as rodadas, "
        "(select count(*) from v_questoes q where q.concurso_id = c.id and q.usuario_id = %s "
        "  and q.resultado is not null) as questoes, "
        "(select avg(case q.resultado when 'Certo' then 1 when 'Errado' then -1 else 0 end) "
        "   from v_questoes q where q.concurso_id = c.id and q.usuario_id = %s and q.resultado is not null) as liquido "
        "from concursos c where c.ativo order by c.ordem, c.nome", (usuario_id, usuario_id, usuario_id))


def config_concurso(c: dict) -> dict:
    """Estrutura da prova que o painel usa nas contas (itens, pesos e mínimos de cada prova)."""
    provas = consulta("select codigo, nome, itens, peso::float as peso, minimo::float as minimo "
                      "from provas where concurso_id = %s order by ordem, codigo", (int(c["id"]),))
    num = lambda v: None if v is None or v != v else float(v)
    return {
        "rotulo": c.get("rotulo") or c.get("nome"),
        "nome": c.get("nome"),
        "cargo": c.get("cargo"),
        "pontos_total": num(c.get("pontos_total")),
        "minimo_total": num(c.get("minimo_total")),
        "provas": [{k: (None if (isinstance(v, float) and v != v) else v) for k, v in r.items()}
                   for r in provas.to_dict("records")],
    }


def dados_painel(c: dict, usuario_id: int) -> dict:
    """Os três conjuntos que o painel lia dos CSVs, agora vindos do banco, e a estrutura da prova."""
    concurso_id = int(c["id"])
    assuntos = consulta(
        "select va.codigo, va.prova, va.disciplina, va.ordem::text as item, va.assunto, a.descricao "
        "from v_assuntos va join assuntos a on a.id = va.assunto_id "
        "where va.concurso_id = %s order by va.prova, va.disciplina_codigo, va.ordem", (concurso_id,))
    historico = consulta(
        "select rodada, coalesce(to_char(data, 'DD/MM/YYYY'), '') as data, numero::text as questao, "
        "codigo, coalesce(subitem, '') as subitem, prova, disciplina, assunto, coalesce(tema, '') as tema, "
        "enunciado, gabarito, resposta, coalesce(observacao, '') as observacao "
        "from v_questoes where concurso_id = %s and usuario_id = %s and resposta is not null "
        "order by rodada, numero", (concurso_id, usuario_id))
    subitens = consulta(
        "select s.codigo as id, a.codigo, split_part(s.codigo, '.', 3) || '.' || split_part(s.codigo, '.', 4) "
        "as subitem, s.texto from subitens s join v_assuntos a on a.assunto_id = s.assunto_id "
        "where a.concurso_id = %s order by s.codigo", (concurso_id,))
    return {
        "cfg": config_concurso(c),
        "as": assuntos.to_dict("records"),
        "hs": historico.to_dict("records"),
        "si": subitens.to_dict("records"),
    }


def marcas(concurso_id: int, usuario_id: int) -> dict:
    """Questões marcadas como revisadas, na chave que o painel usa (R01-11)."""
    df = consulta(
        "select rodada || '-' || numero as k, assunto as a, disciplina as d from v_questoes "
        "where concurso_id = %s and usuario_id = %s and revisada", (concurso_id, usuario_id))
    return {r.k: {"a": r.a, "d": r.d} for r in df.itertuples()}


def marcar_revisada(concurso_id: int, usuario_id: int, rodada: str, numero: int, revisada: bool) -> None:
    alvo = ("select q.id from questoes q join rodadas r on r.id = q.rodada_id "
            "where r.concurso_id = %s and r.usuario_id = %s and r.codigo = %s and q.numero = %s")
    params = (concurso_id, usuario_id, rodada, numero)
    if revisada:
        escrever(f"insert into revisoes (questao_id) {alvo} on conflict (questao_id) do nothing", params)
    else:
        escrever(f"delete from revisoes where questao_id in ({alvo})", params)


def importar_cgu_questoes(usuario_id: int) -> str:
    return escrever("select importar_cgu_questoes(%s)", (usuario_id,))[0]
