-- Estudo Reverso — login com Google e dados separados por usuário.
-- O edital (concursos, provas, disciplinas, assuntos, subitens) é compartilhado;
-- rodadas (com questões, respostas e revisões) e frases pertencem a um usuário.

create table estudo_reverso.usuarios (
  id                   int generated always as identity primary key,
  email                text unique check (email = lower(email)),
  nome                 text,
  admin                boolean not null default false,
  ativo                boolean not null default true,
  importa_cgu_questoes boolean not null default false,  -- traz rodadas do repositório taijarals/cgu_questoes
  criado_em            timestamptz not null default now(),
  ultimo_acesso        timestamptz
);
alter table estudo_reverso.usuarios enable row level security;

-- Dono dos dados atuais. O e-mail é preenchido no primeiro login com o e-mail de admin dos secrets.
insert into estudo_reverso.usuarios (nome, admin, importa_cgu_questoes) values ('Taijara', true, true);

alter table estudo_reverso.rodadas add column usuario_id int references estudo_reverso.usuarios(id) on delete cascade;
update estudo_reverso.rodadas set usuario_id = (select min(id) from estudo_reverso.usuarios);
alter table estudo_reverso.rodadas alter column usuario_id set not null;
alter table estudo_reverso.rodadas drop constraint rodadas_concurso_id_codigo_key;
alter table estudo_reverso.rodadas add constraint rodadas_usuario_concurso_codigo_key unique (usuario_id, concurso_id, codigo);
create index on estudo_reverso.rodadas (usuario_id);

alter table estudo_reverso.frases add column usuario_id int references estudo_reverso.usuarios(id) on delete cascade;
update estudo_reverso.frases set usuario_id = (select min(id) from estudo_reverso.usuarios);
alter table estudo_reverso.frases alter column usuario_id set not null;
alter table estudo_reverso.frases drop constraint frases_assunto_numero_key;
alter table estudo_reverso.frases add constraint frases_usuario_assunto_numero_key unique (usuario_id, assunto_id, numero);

-- Views por usuário
drop view if exists estudo_reverso.v_prioridades;
drop view if exists estudo_reverso.v_subitens;
drop view if exists estudo_reverso.v_questoes;

create view estudo_reverso.v_questoes with (security_invoker = true) as
select q.id as questao_id, r.usuario_id, r.concurso_id, r.id as rodada_id, r.codigo as rodada, r.data,
       r.status as rodada_status, q.numero,
       va.prova, va.disciplina, va.codigo, va.assunto, va.assunto_id,
       s.codigo as subitem, q.subitem_id, q.tema, q.enunciado, q.gabarito,
       q.explicacao, q.observacao, re.resposta,
       case when re.resposta is null then null
            when re.resposta = 'B' then 'Em branco'
            when re.resposta = q.gabarito then 'Certo'
            else 'Errado' end as resultado,
       (rv.questao_id is not null) as revisada, rv.revisada_em
from estudo_reverso.questoes q
join estudo_reverso.rodadas r on r.id = q.rodada_id
join estudo_reverso.v_assuntos va on va.assunto_id = q.assunto_id
left join estudo_reverso.subitens s on s.id = q.subitem_id
left join estudo_reverso.respostas re on re.questao_id = q.id
left join estudo_reverso.revisoes rv on rv.questao_id = q.id;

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

-- Importação do cgu_questoes passa a gravar no usuário informado
drop function if exists estudo_reverso.importar_cgu_questoes();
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
    insert into estudo_reverso.questoes (rodada_id, numero, assunto_id, subitem_id, tema, enunciado, gabarito, observacao)
    values (v_rod, l[3]::int, v_ass, v_sub, nullif(l[9], ''), l[10], upper(trim(l[11])), nullif(l[13], ''))
    on conflict (rodada_id, numero) do update set
      assunto_id = excluded.assunto_id, subitem_id = excluded.subitem_id, tema = excluded.tema,
      enunciado = excluded.enunciado, gabarito = excluded.gabarito, observacao = excluded.observacao
    returning id into v_q;
    n_q := n_q + 1;
    if upper(trim(l[12])) in ('C', 'E', 'B') then
      insert into estudo_reverso.respostas (questao_id, resposta) values (v_q, upper(trim(l[12])))
      on conflict (questao_id) do update set resposta = excluded.resposta;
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

revoke all on function estudo_reverso.importar_cgu_questoes(int) from public, anon, authenticated;
