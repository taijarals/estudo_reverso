-- Estudo Reverso — banco de questões compartilhado, resolver e revisar no app, geração agendada.
-- A questão passa a existir por si só (banco). A rodada é só uma seleção de questões do banco.
-- Respostas pertencem à rodada (e a rodada, ao usuário); revisões pertencem ao usuário.

-- ---------- Classificação geral (independente de edital) e conceitos-chave ----------
create table estudo_reverso.classificacao (
  id      int generated always as identity primary key,
  pai_id  int references estudo_reverso.classificacao(id) on delete cascade,
  nivel   text not null check (nivel in ('disciplina', 'assunto', 'subassunto')),
  nome    text not null,
  unique nulls not distinct (pai_id, nome)
);

create table estudo_reverso.conceitos (
  id               int generated always as identity primary key,
  nome             text not null,
  explicacao       text not null,
  classificacao_id int references estudo_reverso.classificacao(id) on delete set null,
  criado_em        timestamptz not null default now()
);
create unique index conceitos_nome_key on estudo_reverso.conceitos (lower(nome));

-- ---------- Questões viram banco ----------
alter table estudo_reverso.questoes
  add column justificativa    text,
  add column dificuldade      smallint check (dificuldade between 1 and 3),
  add column classificacao_id int references estudo_reverso.classificacao(id) on delete set null,
  add column origem           text not null default 'importada' check (origem in ('importada', 'chat', 'agenda', 'manual')),
  add column status           text not null default 'ativa' check (status in ('ativa', 'contestada', 'retirada')),
  add column criada_em        timestamptz not null default now(),
  add column chave_externa    text unique;

update estudo_reverso.questoes set justificativa = explicacao where explicacao is not null;
update estudo_reverso.questoes q
   set chave_externa = 'cgu_questoes:' || r.codigo || '#' || q.numero, criada_em = r.criada_em
  from estudo_reverso.rodadas r join estudo_reverso.concursos c on c.id = r.concurso_id
 where r.id = q.rodada_id and c.slug = 'cgu-2026';
update estudo_reverso.questoes q set origem = r.origem
  from estudo_reverso.rodadas r where r.id = q.rodada_id and r.origem in ('chat', 'app') and r.origem <> 'app';

create table estudo_reverso.questao_conceitos (
  questao_id  bigint not null references estudo_reverso.questoes(id) on delete cascade,
  conceito_id int not null references estudo_reverso.conceitos(id) on delete cascade,
  explicacao  text,   -- o porquê desse conceito nesta questão
  primary key (questao_id, conceito_id)
);

-- Ligação com cada edital (uma questão pode servir a vários concursos)
create table estudo_reverso.questao_edital (
  questao_id bigint not null references estudo_reverso.questoes(id) on delete cascade,
  assunto_id int not null references estudo_reverso.assuntos(id) on delete cascade,
  subitem_id int references estudo_reverso.subitens(id) on delete set null,
  primary key (questao_id, assunto_id)
);
create index on estudo_reverso.questao_edital (assunto_id);
insert into estudo_reverso.questao_edital (questao_id, assunto_id, subitem_id)
select id, assunto_id, subitem_id from estudo_reverso.questoes;

-- Rodada = seleção de questões do banco
create table estudo_reverso.rodada_itens (
  rodada_id  int not null references estudo_reverso.rodadas(id) on delete cascade,
  numero     int not null,
  questao_id bigint not null references estudo_reverso.questoes(id) on delete cascade,
  primary key (rodada_id, numero),
  unique (rodada_id, questao_id)
);
create index on estudo_reverso.rodada_itens (questao_id);
insert into estudo_reverso.rodada_itens (rodada_id, numero, questao_id)
select rodada_id, numero, id from estudo_reverso.questoes;

-- Respostas por rodada
create table estudo_reverso.respostas_nova (
  rodada_id     int not null references estudo_reverso.rodadas(id) on delete cascade,
  questao_id    bigint not null references estudo_reverso.questoes(id) on delete cascade,
  resposta      char(1) not null check (resposta in ('C', 'E', 'B')),
  respondida_em timestamptz not null default now(),
  tempo_seg     int,
  primary key (rodada_id, questao_id)
);
insert into estudo_reverso.respostas_nova (rodada_id, questao_id, resposta, respondida_em, tempo_seg)
select q.rodada_id, r.questao_id, r.resposta, r.respondida_em, r.tempo_seg
from estudo_reverso.respostas r join estudo_reverso.questoes q on q.id = r.questao_id;

-- Revisões por usuário
create table estudo_reverso.revisoes_nova (
  usuario_id  int not null references estudo_reverso.usuarios(id) on delete cascade,
  questao_id  bigint not null references estudo_reverso.questoes(id) on delete cascade,
  revisada_em timestamptz not null default now(),
  nota        text,
  primary key (usuario_id, questao_id)
);
insert into estudo_reverso.revisoes_nova (usuario_id, questao_id, revisada_em, nota)
select r.usuario_id, rv.questao_id, rv.revisada_em, rv.nota
from estudo_reverso.revisoes rv
join estudo_reverso.questoes q on q.id = rv.questao_id
join estudo_reverso.rodadas r on r.id = q.rodada_id
on conflict do nothing;

drop view if exists estudo_reverso.v_prioridades;
drop view if exists estudo_reverso.v_subitens;
drop view if exists estudo_reverso.v_questoes;
drop table estudo_reverso.respostas;
drop table estudo_reverso.revisoes;
alter table estudo_reverso.respostas_nova rename to respostas;
alter table estudo_reverso.revisoes_nova rename to revisoes;
alter table estudo_reverso.questoes drop column rodada_id, drop column numero,
  drop column assunto_id, drop column subitem_id, drop column explicacao;

-- Contestação de questão (sai do sorteio até ser revista)
create table estudo_reverso.contestacoes (
  id          int generated always as identity primary key,
  questao_id  bigint not null references estudo_reverso.questoes(id) on delete cascade,
  usuario_id  int not null references estudo_reverso.usuarios(id) on delete cascade,
  motivo      text,
  criada_em   timestamptz not null default now(),
  resolvida_em timestamptz,
  decisao     text check (decisao in ('mantida', 'corrigida', 'retirada'))
);

-- Configuração da geração agendada, por concurso
create table estudo_reverso.geracao_config (
  concurso_id     smallint primary key references estudo_reverso.concursos(id) on delete cascade,
  ativo           boolean not null default false,
  por_dia         int not null default 20,
  limite_ineditas int not null default 200,
  trava_revisao   int not null default 30,
  atualizado_em   timestamptz not null default now()
);
insert into estudo_reverso.geracao_config (concurso_id, ativo)
select id, slug = 'dpe-rn-2026' from estudo_reverso.concursos
on conflict do nothing;

create table estudo_reverso.geracao_execucoes (
  id          int generated always as identity primary key,
  concurso_id smallint not null references estudo_reverso.concursos(id) on delete cascade,
  executada_em timestamptz not null default now(),
  pedidas     int not null,
  cadastradas int not null,
  observacao  text
);

do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'estudo_reverso' loop
    execute format('alter table estudo_reverso.%I enable row level security', t);
  end loop;
end $$;

-- ---------- Views ----------
create view estudo_reverso.v_questoes with (security_invoker = true) as
select q.id as questao_id, r.usuario_id, r.concurso_id, r.id as rodada_id, r.codigo as rodada, r.data,
       r.status as rodada_status, ri.numero,
       va.prova, va.disciplina, va.codigo, va.assunto, va.assunto_id,
       s.codigo as subitem, qe.subitem_id, q.tema, q.enunciado, q.gabarito,
       q.justificativa as explicacao, q.justificativa, q.observacao, q.status as questao_status, re.resposta,
       case when re.resposta is null then null
            when re.resposta = 'B' then 'Em branco'
            when re.resposta = q.gabarito then 'Certo'
            else 'Errado' end as resultado,
       (rv.questao_id is not null) as revisada, rv.revisada_em
from estudo_reverso.rodada_itens ri
join estudo_reverso.rodadas r on r.id = ri.rodada_id
join estudo_reverso.questoes q on q.id = ri.questao_id
join lateral (select qe2.assunto_id, qe2.subitem_id
                from estudo_reverso.questao_edital qe2
                join estudo_reverso.v_assuntos va2 on va2.assunto_id = qe2.assunto_id
               where qe2.questao_id = q.id and va2.concurso_id = r.concurso_id
               limit 1) qe on true
join estudo_reverso.v_assuntos va on va.assunto_id = qe.assunto_id
left join estudo_reverso.subitens s on s.id = qe.subitem_id
left join estudo_reverso.respostas re on re.rodada_id = ri.rodada_id and re.questao_id = ri.questao_id
left join estudo_reverso.revisoes rv on rv.usuario_id = r.usuario_id and rv.questao_id = q.id
where q.status <> 'retirada';

create view estudo_reverso.v_prioridades with (security_invoker = true) as
with cont as (
  select usuario_id, assunto_id,
         count(*) filter (where resultado = 'Certo')     as certas,
         count(*) filter (where resultado = 'Errado')    as erradas,
         count(*) filter (where resultado = 'Em branco') as brancos,
         count(*) filter (where resultado in ('Errado', 'Em branco') and not revisada) as pendentes,
         count(*) filter (where resultado in ('Errado', 'Em branco') and revisada)     as revisadas,
         max(rodada) as ultima_rodada,
         count(distinct subitem_id) as subitens_cobertos
  from estudo_reverso.v_questoes
  where resultado is not null
  group by usuario_id, assunto_id
),
ua as (
  select u.id as usuario_id, va.*
  from estudo_reverso.usuarios u cross join estudo_reverso.v_assuntos va
),
media as (
  select ua.usuario_id, ua.prova_id,
         coalesce(sum(c.certas - c.erradas)::numeric
                  / nullif(sum(c.certas + c.erradas + c.brancos), 0), 0) as media
  from ua left join cont c on c.usuario_id = ua.usuario_id and c.assunto_id = ua.assunto_id
  group by ua.usuario_id, ua.prova_id
),
calc as (
  select ua.*, m.media,
         coalesce(c.certas, 0) certas, coalesce(c.erradas, 0) erradas, coalesce(c.brancos, 0) brancos,
         coalesce(c.pendentes, 0) pendentes, coalesce(c.revisadas, 0) revisadas,
         c.ultima_rodada, coalesce(c.subitens_cobertos, 0) subitens_cobertos,
         (select count(*) from estudo_reverso.subitens s where s.assunto_id = ua.assunto_id) subitens_total,
         coalesce(c.certas + c.erradas + c.brancos, 0) as questoes,
         case when c.certas + c.erradas + c.brancos > 0
              then (c.certas - c.erradas)::numeric / (c.certas + c.erradas + c.brancos) end as liquido
  from ua
  join media m on m.usuario_id = ua.usuario_id and m.prova_id = ua.prova_id
  left join cont c on c.usuario_id = ua.usuario_id and c.assunto_id = ua.assunto_id
)
select calc.*,
       case when questoes > 0 then (questoes * liquido + 3 * media) / (questoes + 3)
            else greatest(-1, media - 0.15) end as liquido_ajustado,
       round(((1 - case when questoes > 0 then (questoes * liquido + 3 * media) / (questoes + 3)
                        else greatest(-1, media - 0.15) end)
              * itens * peso / n_assuntos_prova)::numeric, 2) as pontos_em_jogo,
       case when questoes = 0 then 'Não treinado'
            when liquido < 0.25 then 'Crítico'
            when liquido < 0.6 then 'Atenção'
            else 'Bom' end as status
from calc;


create view estudo_reverso.v_subitens with (security_invoker = true) as
select u.id as usuario_id, s.id as subitem_id, s.codigo as subitem, s.texto, va.*,
       count(q.questao_id) filter (where q.resultado is not null) as questoes,
       count(q.questao_id) filter (where q.resultado = 'Certo')     as certas,
       count(q.questao_id) filter (where q.resultado = 'Errado')    as erradas,
       count(q.questao_id) filter (where q.resultado = 'Em branco') as brancos
from estudo_reverso.usuarios u
cross join estudo_reverso.subitens s
join estudo_reverso.v_assuntos va on va.assunto_id = s.assunto_id
left join estudo_reverso.v_questoes q on q.subitem_id = s.id and q.usuario_id = u.id
group by u.id, s.id, s.codigo, s.texto, va.assunto_id, va.codigo, va.assunto, va.ordem,
         va.disciplina_id, va.disciplina_codigo, va.disciplina, va.prova_id, va.prova,
         va.itens, va.peso, va.minimo, va.concurso_id, va.n_assuntos_prova;


-- Banco de questões de cada concurso
create view estudo_reverso.v_banco with (security_invoker = true) as
select va.concurso_id, q.id as questao_id, q.status, q.origem, q.criada_em, q.dificuldade,
       qe.assunto_id, va.codigo, va.prova, va.disciplina, va.assunto, s.codigo as subitem, q.tema,
       exists (select 1 from estudo_reverso.respostas re join estudo_reverso.rodadas r on r.id = re.rodada_id
                where re.questao_id = q.id and r.concurso_id = va.concurso_id) as resolvida
from estudo_reverso.questoes q
join estudo_reverso.questao_edital qe on qe.questao_id = q.id
join estudo_reverso.v_assuntos va on va.assunto_id = qe.assunto_id
left join estudo_reverso.subitens s on s.id = qe.subitem_id;

-- ---------- Funções ----------

-- Situação do banco de um concurso e quantas questões a agenda pode cadastrar agora
create or replace function estudo_reverso.status_banco(p_slug text)
returns json language sql stable as $$
  with c as (select id, slug from estudo_reverso.concursos where slug = p_slug),
  g as (select gc.* from estudo_reverso.geracao_config gc join c on c.id = gc.concurso_id),
  b as (select count(*) filter (where status = 'ativa' and not resolvida) as ineditas,
               count(*) filter (where status = 'ativa') as ativas,
               count(*) filter (where status = 'contestada') as contestadas,
               count(*) filter (where origem = 'agenda'
                 and (criada_em at time zone 'America/Sao_Paulo')::date = (now() at time zone 'America/Sao_Paulo')::date) as criadas_hoje
          from (select distinct on (questao_id) * from estudo_reverso.v_banco where concurso_id = (select id from c)) x)
  select json_build_object(
    'concurso', p_slug, 'ativo', g.ativo, 'por_dia', g.por_dia, 'limite_ineditas', g.limite_ineditas,
    'trava_revisao', g.trava_revisao, 'ineditas', b.ineditas, 'ativas', b.ativas, 'contestadas', b.contestadas,
    'criadas_hoje', b.criadas_hoje,
    'pode_cadastrar', case when not g.ativo then 0
                           else greatest(0, least(g.por_dia - b.criadas_hoje, g.limite_ineditas - b.ineditas)) end)
  from g, b;
$$;

-- Cadastro de questões pela agenda (valida, respeita os limites e registra a execução)
create or replace function estudo_reverso.cadastrar_questoes(p_slug text, p_questoes json)
returns json language plpgsql as $$
declare
  st json := estudo_reverso.status_banco(p_slug);
  v_con smallint; pode int; item json; k json; v_ass int; v_sub int; v_q bigint;
  v_d int; v_a int; v_s int; v_cls int; v_conc int;
  feitas int := 0; ignoradas int := 0; motivos text[] := '{}';
begin
  if st is null then raise exception 'Concurso % sem configuração de geração', p_slug; end if;
  select id into v_con from estudo_reverso.concursos where slug = p_slug;
  pode := (st->>'pode_cadastrar')::int;
  for item in select * from json_array_elements(p_questoes) loop
    if feitas >= pode then ignoradas := ignoradas + 1; motivos := motivos || 'limite'::text; continue; end if;
    select assunto_id into v_ass from estudo_reverso.v_assuntos where concurso_id = v_con and codigo = item->>'assunto';
    if v_ass is null then ignoradas := ignoradas + 1; motivos := motivos || ('assunto inexistente ' || coalesce(item->>'assunto', '?'))::text; continue; end if;
    if upper(item->>'gabarito') not in ('C', 'E') or coalesce(trim(item->>'enunciado'), '') = ''
       or coalesce(trim(item->>'justificativa'), '') = '' then
      ignoradas := ignoradas + 1; motivos := motivos || 'campos obrigatórios'::text; continue;
    end if;
    if exists (select 1 from estudo_reverso.questoes where lower(trim(enunciado)) = lower(trim(item->>'enunciado'))) then
      ignoradas := ignoradas + 1; motivos := motivos || 'enunciado repetido'::text; continue;
    end if;
    v_sub := null;
    if item->>'subitem' is not null then
      select id into v_sub from estudo_reverso.subitens where assunto_id = v_ass and codigo = item->>'subitem';
    end if;
    -- classificação geral: disciplina > assunto > subassunto
    v_cls := null;
    if item->'classificacao'->>'disciplina' is not null then
      insert into estudo_reverso.classificacao (pai_id, nivel, nome) values (null, 'disciplina', trim(item->'classificacao'->>'disciplina'))
      on conflict (pai_id, nome) do update set nivel = excluded.nivel returning id into v_d;
      v_cls := v_d;
      if item->'classificacao'->>'assunto' is not null then
        insert into estudo_reverso.classificacao (pai_id, nivel, nome) values (v_d, 'assunto', trim(item->'classificacao'->>'assunto'))
        on conflict (pai_id, nome) do update set nivel = excluded.nivel returning id into v_a;
        v_cls := v_a;
        if item->'classificacao'->>'subassunto' is not null then
          insert into estudo_reverso.classificacao (pai_id, nivel, nome) values (v_a, 'subassunto', trim(item->'classificacao'->>'subassunto'))
          on conflict (pai_id, nome) do update set nivel = excluded.nivel returning id into v_s;
          v_cls := v_s;
        end if;
      end if;
    end if;
    insert into estudo_reverso.questoes (enunciado, gabarito, justificativa, tema, dificuldade, classificacao_id, origem, status)
    values (trim(item->>'enunciado'), upper(item->>'gabarito'), trim(item->>'justificativa'), nullif(trim(item->>'tema'), ''),
            nullif(item->>'dificuldade', '')::smallint, v_cls, 'agenda', 'ativa')
    returning id into v_q;
    insert into estudo_reverso.questao_edital (questao_id, assunto_id, subitem_id) values (v_q, v_ass, v_sub);
    for k in select * from json_array_elements(coalesce(item->'conceitos', '[]'::json)) loop
      continue when coalesce(trim(k->>'nome'), '') = '';
      insert into estudo_reverso.conceitos (nome, explicacao, classificacao_id)
      values (trim(k->>'nome'), coalesce(nullif(trim(k->>'explicacao'), ''), trim(k->>'nome')), v_cls)
      on conflict ((lower(nome))) do nothing;
      select id into v_conc from estudo_reverso.conceitos where lower(nome) = lower(trim(k->>'nome'));
      insert into estudo_reverso.questao_conceitos (questao_id, conceito_id, explicacao)
      values (v_q, v_conc, nullif(trim(k->>'explicacao'), '')) on conflict do nothing;
    end loop;
    feitas := feitas + 1;
  end loop;
  insert into estudo_reverso.geracao_execucoes (concurso_id, pedidas, cadastradas, observacao)
  values (v_con, json_array_length(p_questoes), feitas, nullif(array_to_string(motivos, '; '), ''));
  return json_build_object('cadastradas', feitas, 'ignoradas', ignoradas, 'motivos', motivos,
                           'status', estudo_reverso.status_banco(p_slug));
end $$;

-- Erradas e em branco ainda não revisadas (para a trava)
create or replace function estudo_reverso.pendencias_revisao(p_usuario int, p_concurso smallint)
returns int language sql stable as $$
  select count(distinct questao_id)::int from estudo_reverso.v_questoes
   where usuario_id = p_usuario and concurso_id = p_concurso
     and resultado in ('Errado', 'Em branco') and not revisada;
$$;

-- Monta uma rodada nova com questões do banco que a pessoa ainda não fez,
-- dando preferência aos assuntos de maior prioridade dela e variando os assuntos.
create or replace function estudo_reverso.criar_rodada(p_usuario int, p_concurso smallint, p_n int)
returns int language plpgsql as $$
declare v_rod int; v_trava int; v_pend int; v_num int;
begin
  select id into v_rod from estudo_reverso.rodadas
   where usuario_id = p_usuario and concurso_id = p_concurso and status = 'em_andamento'
   order by id desc limit 1;
  if v_rod is not null then return v_rod; end if;

  select coalesce(trava_revisao, 30) into v_trava from estudo_reverso.geracao_config where concurso_id = p_concurso;
  v_pend := estudo_reverso.pendencias_revisao(p_usuario, p_concurso);
  if v_pend >= coalesce(v_trava, 30) then
    raise exception 'TRAVA_REVISAO:%:%', v_pend, coalesce(v_trava, 30);
  end if;

  create temporary table _escolha on commit drop as
  with feitas as (
    select distinct re.questao_id from estudo_reverso.respostas re
    join estudo_reverso.rodadas r on r.id = re.rodada_id where r.usuario_id = p_usuario
  ),
  cand as (
    select distinct on (b.questao_id) b.questao_id, b.assunto_id, coalesce(p.pontos_em_jogo, 1) as pts
    from estudo_reverso.v_banco b
    left join estudo_reverso.v_prioridades p on p.usuario_id = p_usuario and p.assunto_id = b.assunto_id
    where b.concurso_id = p_concurso and b.status = 'ativa'
      and b.questao_id not in (select questao_id from feitas)
  ),
  ordenadas as (
    select questao_id, row_number() over (partition by assunto_id order by random()) as rn,
           pts * (0.6 + random() * 0.8) as nota
    from cand
  )
  select questao_id, row_number() over (order by rn, nota desc) as numero
  from ordenadas order by rn, nota desc limit greatest(1, least(p_n, 100));

  if not exists (select 1 from _escolha) then raise exception 'SEM_QUESTOES'; end if;

  select coalesce(max(nullif(regexp_replace(codigo, '\D', '', 'g'), '')::int), 0) + 1 into v_num
    from estudo_reverso.rodadas where usuario_id = p_usuario and concurso_id = p_concurso;
  insert into estudo_reverso.rodadas (usuario_id, concurso_id, codigo, data, modalidade, origem, status)
  values (p_usuario, p_concurso, 'R' || lpad(v_num::text, 2, '0'), (now() at time zone 'America/Sao_Paulo')::date,
          (select count(*) from _escolha)::text, 'app', 'em_andamento')
  returning id into v_rod;
  insert into estudo_reverso.rodada_itens (rodada_id, numero, questao_id) select v_rod, numero, questao_id from _escolha;
  return v_rod;
end $$;

-- Registra a resposta e fecha a rodada quando todas forem respondidas. Devolve quantas faltam.
create or replace function estudo_reverso.responder(p_usuario int, p_rodada int, p_questao bigint, p_resposta text, p_tempo int default null)
returns int language plpgsql as $$
declare faltam int;
begin
  if not exists (select 1 from estudo_reverso.rodadas r join estudo_reverso.rodada_itens ri on ri.rodada_id = r.id
                  where r.id = p_rodada and r.usuario_id = p_usuario and r.status = 'em_andamento' and ri.questao_id = p_questao) then
    raise exception 'Questão fora da rodada em andamento';
  end if;
  insert into estudo_reverso.respostas (rodada_id, questao_id, resposta, tempo_seg)
  values (p_rodada, p_questao, upper(p_resposta), p_tempo)
  on conflict (rodada_id, questao_id) do update set resposta = excluded.resposta, respondida_em = now();
  select count(*) into faltam from estudo_reverso.rodada_itens ri
   where ri.rodada_id = p_rodada
     and not exists (select 1 from estudo_reverso.respostas re where re.rodada_id = ri.rodada_id and re.questao_id = ri.questao_id);
  if faltam = 0 then
    update estudo_reverso.rodadas set status = 'concluida', concluida_em = now() where id = p_rodada;
  end if;
  return faltam;
end $$;

-- Importação do cgu_questoes adaptada ao banco de questões
drop function if exists estudo_reverso.importar_cgu_questoes(int);
create or replace function estudo_reverso.importar_cgu_questoes(p_usuario int)
returns text language plpgsql as $$
declare
  base constant text := 'https://raw.githubusercontent.com/taijarals/cgu_questoes/main/';
  v_con smallint; l text[]; v_disc int; v_ass int; v_sub int; v_rod int; v_q bigint;
  n_q int := 0; n_r int := 0; n_f int := 0; atual text; m text[];
begin
  if not exists (select 1 from estudo_reverso.usuarios where id = p_usuario) then
    raise exception 'Usuário % não existe', p_usuario;
  end if;
  insert into estudo_reverso.concursos (slug, nome, cargo, banca, data_prova, pontos_total, minimo_total)
  values ('cgu-2026', 'CGU 2026', 'Auditor Federal de Finanças e Controle — TI — Ciência de Dados',
          'Cebraspe', '2026-12-13', 260, 78)
  on conflict (slug) do nothing;
  select id into v_con from estudo_reverso.concursos where slug = 'cgu-2026';

  insert into estudo_reverso.provas (concurso_id, codigo, nome, itens, peso, minimo, ordem) values
    (v_con, 'P1', 'Conhecimentos Básicos', 40, 1, 8, 1),
    (v_con, 'P2', 'Conhecimentos Complementares', 40, 1, 12, 2),
    (v_con, 'P3', 'Conhecimentos Específicos (Ciência de Dados)', 90, 2, 54, 3)
  on conflict (concurso_id, codigo) do nothing;

  -- Edital: codigo,prova,disciplina,item,assunto
  for l in select * from estudo_reverso.csv_linhas(estudo_reverso.baixar(base || 'scripts/edital.csv')) loop
    continue when coalesce(array_length(l, 1), 0) < 5 or l[1] = 'codigo';
    insert into estudo_reverso.disciplinas (prova_id, codigo, nome, proporcao, ordem)
    select p.id, split_part(l[1], '.', 1) || '.' || split_part(l[1], '.', 2), l[3],
           case split_part(l[1], '.', 1) || '.' || split_part(l[1], '.', 2)
             when 'P1.4' then .35 when 'P1.1' then .30 when 'P1.3' then .20 when 'P1.2' then .15
             when 'P2.5' then .25 when 'P2.1' then .25 when 'P2.4' then .20 when 'P2.3' then .15 when 'P2.2' then .15
             when 'P3.3' then .35 when 'P3.1' then .25 when 'P3.2' then .25 when 'P3.4' then .15 end,
           split_part(l[1], '.', 2)::int
    from estudo_reverso.provas p where p.concurso_id = v_con and p.codigo = l[2]
    on conflict (prova_id, codigo) do update set nome = excluded.nome
    returning id into v_disc;
    insert into estudo_reverso.assuntos (disciplina_id, codigo, nome, ordem)
    values (v_disc, l[1], l[5], l[4]::int)
    on conflict (disciplina_id, codigo) do update set nome = excluded.nome, ordem = excluded.ordem;
  end loop;

  -- Subitens: id,codigo,subitem,texto
  for l in select * from estudo_reverso.csv_linhas(estudo_reverso.baixar(base || 'scripts/edital_subitens.csv')) loop
    continue when coalesce(array_length(l, 1), 0) < 4 or l[1] = 'id';
    select assunto_id into v_ass from estudo_reverso.v_assuntos where concurso_id = v_con and codigo = l[2];
    insert into estudo_reverso.subitens (assunto_id, codigo, texto) values (v_ass, l[1], l[4])
    on conflict (assunto_id, codigo) do update set texto = excluded.texto;
  end loop;

  -- Histórico: rodada,data,questao,codigo,subitem,prova,disciplina,assunto,tema,enunciado,gabarito,resposta,observacao
  for l in select * from estudo_reverso.csv_linhas(estudo_reverso.baixar(base || 'dados/historico.csv')) loop
    continue when coalesce(array_length(l, 1), 0) < 12 or l[1] = 'rodada';
    continue when upper(trim(l[11])) not in ('C', 'E');
    insert into estudo_reverso.rodadas (usuario_id, concurso_id, codigo, data, origem, status)
    values (p_usuario, v_con, l[1], case when l[2] ~ '^\d{2}/\d{2}/\d{4}$' then to_date(l[2], 'DD/MM/YYYY') end,
            'importada', 'concluida')
    on conflict (usuario_id, concurso_id, codigo) do update set data = coalesce(excluded.data, estudo_reverso.rodadas.data)
    returning id into v_rod;
    select assunto_id into v_ass from estudo_reverso.v_assuntos where concurso_id = v_con and codigo = l[4];
    select s.id into v_sub from estudo_reverso.subitens s where s.assunto_id = v_ass and s.codigo = nullif(trim(l[5]), '');
    insert into estudo_reverso.questoes (chave_externa, tema, enunciado, gabarito, observacao, origem)
    values ('cgu_questoes:' || l[1] || '#' || l[3], nullif(l[9], ''), l[10], upper(trim(l[11])), nullif(l[13], ''), 'importada')
    on conflict (chave_externa) do update set
      tema = excluded.tema, enunciado = excluded.enunciado, gabarito = excluded.gabarito, observacao = excluded.observacao
    returning id into v_q;
    delete from estudo_reverso.questao_edital qe using estudo_reverso.v_assuntos va
     where qe.questao_id = v_q and va.assunto_id = qe.assunto_id and va.concurso_id = v_con and qe.assunto_id <> v_ass;
    insert into estudo_reverso.questao_edital (questao_id, assunto_id, subitem_id) values (v_q, v_ass, v_sub)
    on conflict (questao_id, assunto_id) do update set subitem_id = excluded.subitem_id;
    insert into estudo_reverso.rodada_itens (rodada_id, numero, questao_id) values (v_rod, l[3]::int, v_q)
    on conflict (rodada_id, numero) do update set questao_id = excluded.questao_id;
    n_q := n_q + 1;
    if upper(trim(l[12])) in ('C', 'E', 'B') then
      insert into estudo_reverso.respostas (rodada_id, questao_id, resposta) values (v_rod, v_q, upper(trim(l[12])))
      on conflict (rodada_id, questao_id) do update set resposta = excluded.resposta;
      n_r := n_r + 1;
    end if;
  end loop;

  -- Frases: "## Pn.d.i — Assunto" seguido de linhas "F<n> - texto"
  v_ass := null;
  foreach atual in array regexp_split_to_array(estudo_reverso.baixar(base || 'frases/frases.md'), E'\n') loop
    m := regexp_match(atual, '^##\s+(P\d+\.\d+\.\d+)');
    if m is not null then
      select assunto_id into v_ass from estudo_reverso.v_assuntos where concurso_id = v_con and codigo = m[1];
      continue;
    end if;
    m := regexp_match(trim(atual), '^F(\d+)\s*-\s*(.+)$');
    if m is not null and v_ass is not null then
      insert into estudo_reverso.frases (usuario_id, assunto_id, numero, texto) values (p_usuario, v_ass, m[1]::int, m[2])
      on conflict (usuario_id, assunto_id, numero) do update set texto = excluded.texto;
      n_f := n_f + 1;
    end if;
  end loop;

  return format('%s questões, %s respostas, %s frases', n_q, n_r, n_f);
end $$;


do $$
declare f text;
begin
  for f in select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'estudo_reverso' loop
    begin
      execute format('revoke all on function %s from public', f);
      execute format('revoke all on function %s from anon, authenticated', f);
    exception when undefined_object then null;
    end;
  end loop;
end $$;
