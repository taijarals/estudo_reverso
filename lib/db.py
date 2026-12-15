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
                  "pontos_total, minimo_total, penaliza_erro, criador_rodada from concursos where slug = %s and ativo", (slug,))
    return None if df.empty else df.iloc[0].to_dict()


def concursos_do_usuario(usuario_id: int) -> pd.DataFrame:
    """Concursos ativos, com um resumo do desempenho da pessoa em cada um."""
    return consulta(
        "select c.slug, coalesce(c.rotulo, c.nome) as rotulo, c.nome, c.cargo, c.data_prova, "
        "(select count(*) from v_assuntos a where a.concurso_id = c.id) as assuntos, "
        "(select count(distinct r.id) from rodadas r where r.concurso_id = c.id and r.usuario_id = %s) as rodadas, "
        "(select count(*) from v_questoes q where q.concurso_id = c.id and q.usuario_id = %s "
        "  and q.resultado is not null) as questoes, "
        "(select avg(case q.resultado when 'Certo' then 1 when 'Errado' then case when c.penaliza_erro then -1 else 0 end "
        "            else 0 end) "
        "   from v_questoes q where q.concurso_id = c.id and q.usuario_id = %s and q.resultado is not null) as liquido, "
        "c.penaliza_erro "
        "from concursos c where c.ativo order by c.ordem, c.nome", (usuario_id, usuario_id, usuario_id))


def config_concurso(c: dict) -> dict:
    """Estrutura da prova que o painel usa nas contas (itens, pesos e mínimos de cada prova)."""
    provas = consulta("select codigo, nome, itens, peso::float as peso, minimo::float as minimo, "
                      "bloco, minimo_bloco::float as minimo_bloco "
                      "from provas where concurso_id = %s order by ordem, codigo", (int(c["id"]),))
    num = lambda v: None if v is None or v != v else float(v)
    return {
        "rotulo": c.get("rotulo") or c.get("nome"),
        "nome": c.get("nome"),
        "cargo": c.get("cargo"),
        "pontos_total": num(c.get("pontos_total")),
        "minimo_total": num(c.get("minimo_total")),
        "penaliza": bool(c.get("penaliza_erro", True)),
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
        "enunciado, "
        # nas de múltipla escolha, o painel recebe o resultado como C/E/B (as contas são as mesmas)
        # e as letras de verdade à parte, só para mostrar
        "case when tipo = 'me' then 'C' else gabarito end as gabarito, "
        "case when tipo = 'me' then case resultado when 'Certo' then 'C' when 'Errado' then 'E' else 'B' end "
        "     else resposta end as resposta, "
        "case when tipo = 'me' then gabarito else '' end as letra_gab, "
        "case when tipo = 'me' then resposta else '' end as letra_resp, "
        "coalesce(observacao, '') as observacao "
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
    """Usada pelo painel (chave R01-11)."""
    q = _executar("select ri.questao_id from rodada_itens ri join rodadas r on r.id = ri.rodada_id "
                  "where r.concurso_id = %s and r.usuario_id = %s and r.codigo = %s and ri.numero = %s",
                  (concurso_id, usuario_id, rodada, numero)).fetchone()
    if q:
        marcar_revisada_q(usuario_id, int(q[0]), revisada)


def marcar_revisada_q(usuario_id: int, questao_id: int, revisada: bool) -> None:
    if revisada:
        escrever("insert into revisoes (usuario_id, questao_id) values (%s, %s) on conflict do nothing",
                 (usuario_id, questao_id))
    else:
        escrever("delete from revisoes where usuario_id = %s and questao_id = %s", (usuario_id, questao_id))


def importar_cgu_questoes(usuario_id: int) -> str:
    return escrever("select importar_cgu_questoes(%s)", (usuario_id,))[0]


# ---------- banco de questões: resolver e revisar (sem cache: muda a cada clique) ----------

def ler(sql: str, params: tuple | None = None) -> pd.DataFrame:
    cur = _executar(sql, params)
    return pd.DataFrame(cur.fetchall(), columns=[c.name for c in cur.description])


def usa_banco(concurso_id: int) -> bool:
    df = consulta("select ativo from geracao_config where concurso_id = %s", (concurso_id,))
    return bool(not df.empty and df.iloc[0]["ativo"])


def situacao(concurso_id: int, usuario_id: int) -> dict:
    """Rodada em andamento, questões inéditas para a pessoa e revisão pendente (com a trava)."""
    em_and = ler("select r.id, r.codigo, r.correcao, r.tipo, count(ri.*) as total, count(re.*) as respondidas "
                 "from rodadas r join rodada_itens ri on ri.rodada_id = r.id "
                 "left join respostas re on re.rodada_id = ri.rodada_id and re.questao_id = ri.questao_id "
                 "where r.usuario_id = %s and r.concurso_id = %s and r.status = 'em_andamento' "
                 "group by r.id order by r.id desc limit 1", (usuario_id, concurso_id))
    disp = ler("select q.tipo, count(distinct b.questao_id) as n from v_banco b join questoes q on q.id = b.questao_id "
               "where b.concurso_id = %s and b.status = 'ativa' "
               "and not exists (select 1 from respostas re join rodadas r on r.id = re.rodada_id "
               "                where r.usuario_id = %s and re.questao_id = b.questao_id) group by q.tipo",
               (concurso_id, usuario_id))
    por_tipo = {r["tipo"]: int(r["n"]) for r in disp.to_dict("records")}
    cfg = ler("select trava_revisao from geracao_config where concurso_id = %s", (concurso_id,))
    pend = _executar("select pendencias_revisao(%s, %s::smallint)", (usuario_id, concurso_id)).fetchone()[0]
    sit = {
        "rodada": None if em_and.empty else em_and.iloc[0].to_dict(),
        "disponiveis": por_tipo.get("ce", 0),
        "disponiveis_me": por_tipo.get("me", 0),
        "pendentes": int(pend),
        "trava": int(cfg.iloc[0]["trava_revisao"]) if not cfg.empty else 30,
    }
    crit = ler("select criador_rodada from concursos where id = %s", (concurso_id,))
    if not crit.empty and crit.iloc[0]["criador_rodada"] == "proporcional":
        sit["proporcional"] = {t: _tamanhos_proporcionais(concurso_id, usuario_id, t) for t in ("ce", "me")}
    return sit


def _tamanhos_proporcionais(concurso_id: int, usuario_id: int, tipo: str) -> dict:
    """Concursos com criador proporcional: tamanhos de rodada possíveis (múltiplos do bloco mínimo, até 100)
    e as provas (disciplinas) sem questões novas suficientes para um bloco."""
    df = ler("select prova, nome, cota_bloco, disponiveis from disponiveis_por_prova(%s, %s::smallint, %s)",
             (usuario_id, concurso_id, tipo))
    if df.empty or int(df["cota_bloco"].sum()) == 0:
        return {"bloco": 0, "tamanhos": [], "faltam": [], "cotas": []}
    bloco = int(df["cota_bloco"].sum())
    blocos = int(min(int(r.disponiveis) // int(r.cota_bloco) for r in df.itertuples() if int(r.cota_bloco) > 0))
    tamanhos = [bloco * k for k in (1, 2, 3, 5) if k <= blocos and bloco * k <= 100]
    nome = lambda n: n.split(" (")[0]
    return {"bloco": bloco, "tamanhos": tamanhos,
            "faltam": [nome(r.nome) for r in df.itertuples() if int(r.disponiveis) < int(r.cota_bloco)],
            "cotas": [{"prova": r.prova, "nome": nome(r.nome), "cota": int(r.cota_bloco)} for r in df.itertuples()]}


def criar_rodada(usuario_id: int, concurso_id: int, n: int, correcao: str = "final", tipo: str = "ce") -> int:
    tipo = tipo if tipo in ("ce", "me") else "ce"
    rid = _executar("select criar_rodada(%s, %s::smallint, %s, %s)", (usuario_id, concurso_id, n, tipo)).fetchone()[0]
    if correcao in ("gabarito", "completa"):
        _executar("update rodadas set correcao = %s where id = %s and usuario_id = %s", (correcao, rid, usuario_id))
    consulta.clear()
    return int(rid)


def itens_rodada(rodada_id: int) -> pd.DataFrame:
    return ler("select ri.numero, q.id as questao_id, q.enunciado, va.prova, va.disciplina, va.codigo, va.assunto, "
               "re.resposta, q.gabarito, q.justificativa, q.tipo, "
               "coalesce((select json_agg(json_build_object('letra', a.letra, 'texto', a.texto, 'explicacao', a.explicacao) "
               "          order by a.letra) from alternativas a where a.questao_id = q.id), '[]'::json) as alternativas, "
               "coalesce((select json_agg(json_build_object('nome', c.nome, 'explicacao', coalesce(qc.explicacao, c.explicacao)) "
               "          order by c.nome) from questao_conceitos qc join conceitos c on c.id = qc.conceito_id "
               "          where qc.questao_id = q.id), '[]'::json) as conceitos "
               "from rodada_itens ri join rodadas r on r.id = ri.rodada_id "
               "join questoes q on q.id = ri.questao_id "
               "join lateral (select qe.assunto_id from questao_edital qe join v_assuntos v2 on v2.assunto_id = qe.assunto_id "
               "              where qe.questao_id = q.id and v2.concurso_id = r.concurso_id limit 1) qe on true "
               "join v_assuntos va on va.assunto_id = qe.assunto_id "
               "left join respostas re on re.rodada_id = ri.rodada_id and re.questao_id = ri.questao_id "
               "where ri.rodada_id = %s order by ri.numero", (rodada_id,))


def responder(usuario_id: int, rodada_id: int, questao_id: int, resposta: str, tempo: int | None) -> int:
    faltam = _executar("select responder(%s, %s, %s, %s, %s)",
                       (usuario_id, rodada_id, questao_id, resposta, tempo)).fetchone()[0]
    if faltam == 0:
        consulta.clear()  # rodada fechada: painel e listas precisam ver o resultado novo
    return int(faltam)


def respostas_rodada(rodada_id: int) -> dict[int, str]:
    """Só as respostas já gravadas na rodada (consulta leve, usada a cada resposta)."""
    cur = _executar("select questao_id, resposta from respostas where rodada_id = %s", (rodada_id,))
    return {int(q): r for q, r in cur.fetchall()}


def resultado_rodada(rodada_id: int) -> pd.DataFrame:
    return ler("select v.numero, v.codigo, v.assunto, v.resultado, v.revisada, v.prova, p.nome as prova_nome, "
               "p.peso, p.ordem from v_questoes v join provas p on p.concurso_id = v.concurso_id and p.codigo = v.prova "
               "where v.rodada_id = %s order by v.numero", (rodada_id,))


def para_revisar(concurso_id: int, usuario_id: int, incluir_revisadas: bool) -> pd.DataFrame:
    filtro = "" if incluir_revisadas else "and not v.revisada"
    return ler(
        "select v.questao_id, v.rodada, v.numero, v.codigo, v.assunto, v.disciplina, v.prova, v.subitem, v.tema, "
        "v.enunciado, v.gabarito, v.resposta, v.resultado, v.justificativa, v.revisada, v.rodada_id, "
        "q.status as questao_status, q.tipo, "
        "coalesce((select json_agg(json_build_object('letra', a.letra, 'texto', a.texto, 'explicacao', a.explicacao) "
        "          order by a.letra) from alternativas a where a.questao_id = q.id), '[]'::json) as alternativas, "
        "coalesce((select json_agg(json_build_object('nome', c.nome, 'explicacao', coalesce(qc.explicacao, c.explicacao)) "
        "          order by c.nome) from questao_conceitos qc join conceitos c on c.id = qc.conceito_id "
        "          where qc.questao_id = v.questao_id), '[]'::json) as conceitos "
        "from v_questoes v join questoes q on q.id = v.questao_id "
        "left join assunto_incidencia ai on ai.assunto_id = v.assunto_id "
        f"where v.concurso_id = %s and v.usuario_id = %s and v.resultado in ('Errado', 'Em branco') {filtro} "
        # assuntos que a banca mais cobra primeiro (concurso sem incidência: ordem de sempre)
        "order by coalesce(ai.nivel, 2) desc, v.rodada_id desc, v.numero", (concurso_id, usuario_id))


def contestar(usuario_id: int, questao_id: int, motivo: str) -> None:
    escrever("insert into contestacoes (questao_id, usuario_id, motivo) values (%s, %s, %s)",
             (questao_id, usuario_id, motivo.strip() or None))
    escrever("update questoes set status = 'contestada' where id = %s and status = 'ativa'", (questao_id,))


# ---------- relatórios de desempenho (a cada 5 dias, feitos pela tarefa agendada) ----------

def relatorios(concurso_id: int, usuario_id: int) -> pd.DataFrame:
    return ler("select id, periodo_inicio, periodo_fim, respostas, certas, erradas, brancos, conteudo "
               "from relatorios where concurso_id = %s and usuario_id = %s order by periodo_fim desc",
               (concurso_id, usuario_id))
