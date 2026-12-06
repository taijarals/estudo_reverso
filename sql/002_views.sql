-- Views de leitura do painel

create or replace view estudo_reverso.v_assuntos with (security_invoker = true) as
select a.id as assunto_id, a.codigo, a.nome as assunto, a.ordem,
       d.id as disciplina_id, d.codigo as disciplina_codigo, d.nome as disciplina,
       p.id as prova_id, p.codigo as prova, p.itens, p.peso, p.minimo,
       p.concurso_id,
       count(*) over (partition by p.id) as n_assuntos_prova
from estudo_reverso.assuntos a
join estudo_reverso.disciplinas d on d.id = a.disciplina_id
join estudo_reverso.provas p on p.id = d.prova_id;

create or replace view estudo_reverso.v_questoes with (security_invoker = true) as
select q.id as questao_id, r.concurso_id, r.id as rodada_id, r.codigo as rodada, r.data,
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

-- Prioridade por assunto: mesma conta do painel atual.
-- Líquido ajustado = (n·líquido + K·média da prova)/(n+K), K = 3; sem questões: média − 0,15.
-- Pontos em jogo = (1 − ajustado) · itens · peso ÷ nº de assuntos da prova.
create or replace view estudo_reverso.v_prioridades with (security_invoker = true) as
with cont as (
  select assunto_id,
         count(*) filter (where resultado = 'Certo')     as certas,
         count(*) filter (where resultado = 'Errado')    as erradas,
         count(*) filter (where resultado = 'Em branco') as brancos,
         count(*) filter (where resultado in ('Errado', 'Em branco') and not revisada) as pendentes,
         count(*) filter (where resultado in ('Errado', 'Em branco') and revisada)     as revisadas,
         max(rodada) as ultima_rodada,
         count(distinct subitem_id) as subitens_cobertos
  from estudo_reverso.v_questoes
  where resultado is not null
  group by assunto_id
),
media as (
  select va.prova_id,
         coalesce(sum(c.certas - c.erradas)::numeric
                  / nullif(sum(c.certas + c.erradas + c.brancos), 0), 0) as media
  from estudo_reverso.v_assuntos va
  left join cont c on c.assunto_id = va.assunto_id
  group by va.prova_id
),
base as (
  select va.*, m.media,
         coalesce(c.certas, 0) certas, coalesce(c.erradas, 0) erradas, coalesce(c.brancos, 0) brancos,
         coalesce(c.pendentes, 0) pendentes, coalesce(c.revisadas, 0) revisadas,
         c.ultima_rodada, coalesce(c.subitens_cobertos, 0) subitens_cobertos,
         (select count(*) from estudo_reverso.subitens s where s.assunto_id = va.assunto_id) subitens_total
  from estudo_reverso.v_assuntos va
  join media m on m.prova_id = va.prova_id
  left join cont c on c.assunto_id = va.assunto_id
),
calc as (
  select b.*, (certas + erradas + brancos) as questoes,
         case when certas + erradas + brancos > 0
              then (certas - erradas)::numeric / (certas + erradas + brancos) end as liquido
  from base b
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

create or replace view estudo_reverso.v_subitens with (security_invoker = true) as
select s.id as subitem_id, s.codigo as subitem, s.texto, va.*,
       count(q.questao_id) filter (where q.resultado is not null) as questoes,
       count(*) filter (where q.resultado = 'Certo')     as certas,
       count(*) filter (where q.resultado = 'Errado')    as erradas,
       count(*) filter (where q.resultado = 'Em branco') as brancos
from estudo_reverso.subitens s
join estudo_reverso.v_assuntos va on va.assunto_id = s.assunto_id
left join estudo_reverso.v_questoes q on q.subitem_id = s.id
group by s.id, s.codigo, s.texto, va.assunto_id, va.codigo, va.assunto, va.ordem,
         va.disciplina_id, va.disciplina_codigo, va.disciplina, va.prova_id, va.prova,
         va.itens, va.peso, va.minimo, va.concurso_id, va.n_assuntos_prova;
