-- Cada concurso tem o seu próprio criador de rodada.
--   padrao       = o sorteio de sempre (CGU, DPE RN, SEFAZ): um assunto por vez, pelos pontos em jogo.
--   proporcional = simulado na proporção da prova real (SAEB): a cota de cada prova (disciplina) é
--                  itens × tamanho ÷ total de itens. No SAEB o bloco mínimo é de 20 questões:
--                  LP 2, as outras seis Gerais 1 cada, as quatro Específicas 3 cada.
-- criar_rodada continua com a mesma assinatura e só encaminha para o criador do concurso,
-- então o app chama tudo do mesmo jeito.

alter table estudo_reverso.concursos add column if not exists criador_rodada text not null default 'padrao';
alter table estudo_reverso.concursos drop constraint if exists concursos_criador_rodada_check;
alter table estudo_reverso.concursos add constraint concursos_criador_rodada_check
  check (criador_rodada in ('padrao', 'proporcional'));
update estudo_reverso.concursos set criador_rodada = 'proporcional' where slug = 'saeb-2026';

-- ---------- 1) Criador padrão: o mesmo código de antes (011), só com outro nome ----------
create or replace function estudo_reverso.criar_rodada_padrao(p_usuario integer, p_concurso smallint, p_n integer,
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

-- ---------- 2) Criador proporcional ----------

-- Cota de cada prova num bloco mínimo (itens ÷ mdc dos itens) e questões inéditas da pessoa em cada uma.
-- O tamanho do bloco é a soma das cotas (SAEB: 2 + 6×1 + 4×3 = 20).
create or replace function estudo_reverso.disponiveis_por_prova(p_usuario integer, p_concurso smallint,
                                                                p_tipo text default 'ce')
 returns table (prova_id smallint, prova text, nome text, ordem int, itens int, peso numeric,
                cota_bloco int, disponiveis int)
 language plpgsql stable as $function$
#variable_conflict use_column
declare v_mdc int := 0; v_i int;
begin
  for v_i in select p.itens from estudo_reverso.provas p where p.concurso_id = p_concurso loop
    v_mdc := gcd(v_mdc, v_i);
  end loop;
  return query
  with feitas as (
    select distinct re.questao_id from estudo_reverso.respostas re
    join estudo_reverso.rodadas r on r.id = re.rodada_id where r.usuario_id = p_usuario
  ),
  disp as (
    select va.prova_id, count(distinct b.questao_id)::int as n
    from estudo_reverso.v_banco b
    join estudo_reverso.v_assuntos va on va.assunto_id = b.assunto_id
    join estudo_reverso.questoes q on q.id = b.questao_id and q.tipo = coalesce(p_tipo, 'ce')
    where b.concurso_id = p_concurso and b.status = 'ativa'
      and b.questao_id not in (select questao_id from feitas)
    group by va.prova_id
  )
  select p.id, p.codigo, p.nome, p.ordem, p.itens, p.peso, (p.itens / nullif(v_mdc, 0))::int, coalesce(d.n, 0)
  from estudo_reverso.provas p left join disp d on d.prova_id = p.id
  where p.concurso_id = p_concurso
  order by p.ordem;
end $function$;

-- Escolhe as questões sem gravar nada (dá para testar com select).
-- Dentro de cada prova: primeiro um assunto de cada (rodízio), começando pelos que a pessoa menos
-- resolveu; no empate, os de mais pontos em jogo. Numeração na ordem da prova real (Gerais, depois Específicas).
create or replace function estudo_reverso.escolher_proporcional(p_usuario integer, p_concurso smallint, p_n integer,
                                                                p_tipo text default 'ce')
 returns table (numero int, questao_id bigint, prova text, assunto_id int)
 language plpgsql volatile as $function$
#variable_conflict use_column
declare v_bloco int; v_faltam text;
begin
  select sum(cota_bloco) into v_bloco from estudo_reverso.disponiveis_por_prova(p_usuario, p_concurso, p_tipo);
  if coalesce(v_bloco, 0) = 0 or p_n < v_bloco or p_n % v_bloco <> 0 or p_n > 100 then
    raise exception 'TAMANHO_INVALIDO:%', v_bloco;
  end if;

  select string_agg(d.prova, ',' order by d.ordem) into v_faltam
    from estudo_reverso.disponiveis_por_prova(p_usuario, p_concurso, p_tipo) d
   where d.disponiveis < d.cota_bloco * (p_n / v_bloco);
  if v_faltam is not null then raise exception 'SEM_QUESTOES_PROVA:%', v_faltam; end if;

  return query
  with cotas as (
    select d.prova_id, d.prova, d.ordem, d.cota_bloco * (p_n / v_bloco) as cota
    from estudo_reverso.disponiveis_por_prova(p_usuario, p_concurso, p_tipo) d
  ),
  feitas as (
    select distinct re.questao_id from estudo_reverso.respostas re
    join estudo_reverso.rodadas r on r.id = re.rodada_id where r.usuario_id = p_usuario
  ),
  vistas as (
    select v.assunto_id, count(*) as n from estudo_reverso.v_questoes v
    where v.usuario_id = p_usuario and v.concurso_id = p_concurso and v.resultado is not null
    group by v.assunto_id
  ),
  cand as (
    select distinct on (b.questao_id) b.questao_id, b.assunto_id, va.prova_id,
           coalesce(vi.n, 0) as vistas, coalesce(pr.pontos_em_jogo, 1) as pts
    from estudo_reverso.v_banco b
    join estudo_reverso.v_assuntos va on va.assunto_id = b.assunto_id
    join estudo_reverso.questoes q on q.id = b.questao_id and q.tipo = coalesce(p_tipo, 'ce')
    left join vistas vi on vi.assunto_id = b.assunto_id
    left join estudo_reverso.v_prioridades pr on pr.usuario_id = p_usuario and pr.assunto_id = b.assunto_id
    where b.concurso_id = p_concurso and b.status = 'ativa'
      and b.questao_id not in (select fe.questao_id from feitas fe)
  ),
  ordenadas as (
    select c.*, row_number() over (partition by c.assunto_id order by random()) as rn,
           c.pts * (0.6 + random() * 0.8) as nota
    from cand c
  ),
  por_prova as (
    select o.*, row_number() over (partition by o.prova_id order by o.rn, o.vistas, o.nota desc) as pos
    from ordenadas o
  )
  select (row_number() over (order by ct.ordem, pp.pos))::int, pp.questao_id, ct.prova, pp.assunto_id
  from por_prova pp join cotas ct on ct.prova_id = pp.prova_id
  where pp.pos <= ct.cota
  order by ct.ordem, pp.pos;
end $function$;

create or replace function estudo_reverso.criar_rodada_proporcional(p_usuario integer, p_concurso smallint,
                                                                    p_n integer, p_tipo text default 'ce')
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
  select e.numero, e.questao_id from estudo_reverso.escolher_proporcional(p_usuario, p_concurso, p_n, p_tipo) e;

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

-- ---------- 3) Roteador: mesma assinatura de sempre ----------
create or replace function estudo_reverso.criar_rodada(p_usuario integer, p_concurso smallint, p_n integer,
                                                       p_tipo text default 'ce')
 returns integer language plpgsql as $function$
declare v_criador text;
begin
  select criador_rodada into v_criador from estudo_reverso.concursos where id = p_concurso;
  if v_criador = 'proporcional' then
    return estudo_reverso.criar_rodada_proporcional(p_usuario, p_concurso, p_n, p_tipo);
  end if;
  return estudo_reverso.criar_rodada_padrao(p_usuario, p_concurso, p_n, p_tipo);
end $function$;
