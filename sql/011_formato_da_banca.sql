-- Formato e pontuação de cada banca.
-- 1) concursos.penaliza_erro: no Cebraspe C/E (CGU) um erro anula um acerto; na DPE RN-26 (Cebraspe,
--    múltipla escolha, item 8.13.2 do edital) e no SAEB 26 (Cesgranrio) errar não desconta.
-- 2) Questões de múltipla escolha (tipo 'me'), com cinco alternativas e explicação de cada uma, para o
--    modo "simulado no formato da prova". O C/E (tipo 'ce') continua sendo o modo de diagnóstico.
--    Em branco: 'B' nas C/E; 'X' nas de múltipla escolha (onde B é alternativa).

alter table estudo_reverso.concursos add column if not exists penaliza_erro boolean not null default true;
update estudo_reverso.concursos set penaliza_erro = false where slug in ('dpe-rn-2026', 'saeb-2026');

alter table estudo_reverso.questoes add column if not exists tipo text not null default 'ce';
alter table estudo_reverso.questoes drop constraint if exists questoes_tipo_check;
alter table estudo_reverso.questoes add constraint questoes_tipo_check check (tipo in ('ce', 'me'));
alter table estudo_reverso.questoes drop constraint if exists questoes_gabarito_check;
alter table estudo_reverso.questoes add constraint questoes_gabarito_check
  check ((tipo = 'ce' and gabarito in ('C', 'E')) or (tipo = 'me' and gabarito in ('A', 'B', 'C', 'D', 'E')));

alter table estudo_reverso.respostas drop constraint if exists respostas_nova_resposta_check;
alter table estudo_reverso.respostas drop constraint if exists respostas_resposta_check;
alter table estudo_reverso.respostas add constraint respostas_resposta_check
  check (resposta in ('A', 'B', 'C', 'D', 'E', 'X'));

alter table estudo_reverso.rodadas add column if not exists tipo text not null default 'ce';
alter table estudo_reverso.rodadas drop constraint if exists rodadas_tipo_check;
alter table estudo_reverso.rodadas add constraint rodadas_tipo_check check (tipo in ('ce', 'me'));

create table if not exists estudo_reverso.alternativas (
  questao_id bigint not null references estudo_reverso.questoes(id) on delete cascade,
  letra char(1) not null check (letra in ('A', 'B', 'C', 'D', 'E')),
  texto text not null,
  explicacao text,
  primary key (questao_id, letra)
);
alter table estudo_reverso.alternativas enable row level security;

-- resultado: 'X' (ou 'B' numa C/E) = em branco
create or replace view estudo_reverso.v_questoes as
 SELECT q.id AS questao_id, r.usuario_id, r.concurso_id, r.id AS rodada_id, r.codigo AS rodada, r.data,
    r.status AS rodada_status, ri.numero, va.prova, va.disciplina, va.codigo, va.assunto, va.assunto_id,
    s.codigo AS subitem, qe.subitem_id, q.tema, q.enunciado, q.gabarito, q.justificativa AS explicacao,
    q.justificativa, q.observacao, q.status AS questao_status, re.resposta,
    CASE
      WHEN re.resposta IS NULL THEN NULL::text
      WHEN re.resposta = 'X' OR (q.tipo = 'ce' AND re.resposta = 'B') THEN 'Em branco'::text
      WHEN re.resposta = q.gabarito THEN 'Certo'::text
      ELSE 'Errado'::text
    END AS resultado,
    (rv.questao_id IS NOT NULL) AS revisada, rv.revisada_em, q.tipo
   FROM estudo_reverso.rodada_itens ri
     JOIN estudo_reverso.rodadas r ON r.id = ri.rodada_id
     JOIN estudo_reverso.questoes q ON q.id = ri.questao_id
     JOIN LATERAL ( SELECT qe2.assunto_id, qe2.subitem_id
           FROM estudo_reverso.questao_edital qe2
             JOIN estudo_reverso.v_assuntos va2 ON va2.assunto_id = qe2.assunto_id
          WHERE qe2.questao_id = q.id AND va2.concurso_id = r.concurso_id
         LIMIT 1) qe ON true
     JOIN estudo_reverso.v_assuntos va ON va.assunto_id = qe.assunto_id
     LEFT JOIN estudo_reverso.subitens s ON s.id = qe.subitem_id
     LEFT JOIN estudo_reverso.respostas re ON re.rodada_id = ri.rodada_id AND re.questao_id = ri.questao_id
     LEFT JOIN estudo_reverso.revisoes rv ON rv.usuario_id = r.usuario_id AND rv.questao_id = q.id
  WHERE q.status <> 'retirada'::text;

-- criar_rodada passa a receber o tipo de questão ('ce' diagnóstico, 'me' formato da prova)
drop function if exists estudo_reverso.criar_rodada(integer, smallint, integer);
create or replace function estudo_reverso.criar_rodada(p_usuario integer, p_concurso smallint, p_n integer,
                                                       p_tipo text default 'ce')
 returns integer language plpgsql as $function$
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
    join estudo_reverso.questoes q on q.id = b.questao_id and q.tipo = coalesce(p_tipo, 'ce')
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
  insert into estudo_reverso.rodadas (usuario_id, concurso_id, codigo, data, modalidade, origem, status, tipo)
  values (p_usuario, p_concurso, 'R' || lpad(v_num::text, 2, '0'), (now() at time zone 'America/Sao_Paulo')::date,
          (select count(*) from _escolha)::text, 'app', 'em_andamento', coalesce(p_tipo, 'ce'))
  returning id into v_rod;
  insert into estudo_reverso.rodada_itens (rodada_id, numero, questao_id) select v_rod, numero, questao_id from _escolha;
  return v_rod;
end $function$;

-- cadastrar_questoes aceita também "tipo": "me" com "alternativas": [{"letra","texto","explicacao"} x5]
create or replace function estudo_reverso.cadastrar_questoes(p_slug text, p_questoes json)
 returns json language plpgsql as $function$
declare
  st json := estudo_reverso.status_banco(p_slug);
  v_con smallint; pode int; item json; k json; al json; v_ass int; v_sub int; v_q bigint;
  v_d int; v_a int; v_s int; v_cls int; v_conc int; v_tipo text; v_gab text;
  feitas int := 0; ignoradas int := 0; motivos text[] := '{}';
begin
  if st is null then raise exception 'Concurso % sem configuração de geração', p_slug; end if;
  select id into v_con from estudo_reverso.concursos where slug = p_slug;
  pode := (st->>'pode_cadastrar')::int;
  for item in select * from json_array_elements(p_questoes) loop
    if feitas >= pode then ignoradas := ignoradas + 1; motivos := motivos || 'limite'::text; continue; end if;
    select assunto_id into v_ass from estudo_reverso.v_assuntos where concurso_id = v_con and codigo = item->>'assunto';
    if v_ass is null then ignoradas := ignoradas + 1; motivos := motivos || ('assunto inexistente ' || coalesce(item->>'assunto', '?'))::text; continue; end if;
    v_tipo := coalesce(lower(item->>'tipo'), 'ce');
    v_gab := upper(coalesce(item->>'gabarito', ''));
    if v_tipo not in ('ce', 'me') or coalesce(trim(item->>'enunciado'), '') = '' or coalesce(trim(item->>'justificativa'), '') = ''
       or (v_tipo = 'ce' and v_gab not in ('C', 'E'))
       or (v_tipo = 'me' and (v_gab not in ('A', 'B', 'C', 'D', 'E')
            or json_array_length(coalesce(item->'alternativas', '[]'::json)) <> 5
            or (select count(distinct upper(a->>'letra')) from json_array_elements(item->'alternativas') a
                 where upper(a->>'letra') in ('A', 'B', 'C', 'D', 'E') and coalesce(trim(a->>'texto'), '') <> '') <> 5)) then
      ignoradas := ignoradas + 1; motivos := motivos || 'campos obrigatórios'::text; continue;
    end if;
    if exists (select 1 from estudo_reverso.questoes where lower(trim(enunciado)) = lower(trim(item->>'enunciado'))) then
      ignoradas := ignoradas + 1; motivos := motivos || 'enunciado repetido'::text; continue;
    end if;
    v_sub := null;
    if item->>'subitem' is not null then
      select id into v_sub from estudo_reverso.subitens where assunto_id = v_ass and codigo = item->>'subitem';
    end if;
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
    insert into estudo_reverso.questoes (enunciado, gabarito, justificativa, tema, dificuldade, classificacao_id, origem, status, tipo)
    values (trim(item->>'enunciado'), v_gab, trim(item->>'justificativa'), nullif(trim(item->>'tema'), ''),
            nullif(item->>'dificuldade', '')::smallint, v_cls, 'agenda', 'ativa', v_tipo)
    returning id into v_q;
    if v_tipo = 'me' then
      for al in select * from json_array_elements(item->'alternativas') loop
        insert into estudo_reverso.alternativas (questao_id, letra, texto, explicacao)
        values (v_q, upper(al->>'letra'), trim(al->>'texto'), nullif(trim(al->>'explicacao'), ''));
      end loop;
    end if;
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
end $function$;
