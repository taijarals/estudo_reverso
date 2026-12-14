-- Estudo Reverso — relatório de desempenho a cada 5 dias, escrito pela tarefa agendada que gera as questões.
-- Um relatório por usuário e concurso, com no máximo uma página: desempenho, pontos fortes, a melhorar e
-- conhecimentos faltantes. O app mostra os relatórios na página "Relatórios" de cada concurso.

create table estudo_reverso.relatorios (
  id             int generated always as identity primary key,
  concurso_id    int not null references estudo_reverso.concursos(id) on delete cascade,
  usuario_id     int not null references estudo_reverso.usuarios(id) on delete cascade,
  periodo_inicio timestamptz not null,
  periodo_fim    timestamptz not null,
  respostas      int not null default 0,
  certas         int not null default 0,
  erradas        int not null default 0,
  brancos        int not null default 0,
  conteudo       text not null,            -- markdown
  criado_em      timestamptz not null default now(),
  unique (concurso_id, usuario_id, periodo_fim)
);
create index on estudo_reverso.relatorios (usuario_id, concurso_id, periodo_fim desc);
alter table estudo_reverso.relatorios enable row level security;

-- Respostas com resultado e data (base dos relatórios)
create or replace view estudo_reverso.v_respostas with (security_invoker = true) as
select vq.*, re.respondida_em, re.tempo_seg
from estudo_reverso.v_questoes vq
join estudo_reverso.respostas re on re.rodada_id = vq.rodada_id and re.questao_id = vq.questao_id;

-- Quem precisa de relatório agora: usuário ativo, com respostas novas, e 5 dias desde o último relatório
-- (ou, se nunca teve, 5 dias desde a primeira resposta neste concurso).
create or replace function estudo_reverso.relatorios_pendentes(p_slug text, p_dias int default 5)
returns table (usuario_id int, nome text, email text, desde timestamptz, ate timestamptz, respostas_novas int)
language sql stable as $$
  with c as (select id from estudo_reverso.concursos where slug = p_slug),
  u as (
    select r.usuario_id,
           min(r.respondida_em) as primeira,
           (select max(rl.periodo_fim) from estudo_reverso.relatorios rl
             where rl.usuario_id = r.usuario_id and rl.concurso_id = (select id from c)) as ultimo
    from estudo_reverso.v_respostas r
    where r.concurso_id = (select id from c)
    group by r.usuario_id
  )
  select u.usuario_id, us.nome, us.email, coalesce(u.ultimo, u.primeira) as desde, now() as ate,
         (select count(*)::int from estudo_reverso.v_respostas r
           where r.usuario_id = u.usuario_id and r.concurso_id = (select id from c)
             and r.respondida_em > coalesce(u.ultimo, '-infinity')) as respostas_novas
  from u join estudo_reverso.usuarios us on us.id = u.usuario_id and us.ativo
  where coalesce(u.ultimo, u.primeira) <= now() - make_interval(days => p_dias)
    and exists (select 1 from estudo_reverso.v_respostas r
                 where r.usuario_id = u.usuario_id and r.concurso_id = (select id from c)
                   and r.respondida_em > coalesce(u.ultimo, '-infinity'))
  order by u.usuario_id;
$$;

-- Monta o relatório no formato padrão (o mesmo para qualquer usuário e concurso), em markdown.
-- A tarefa agendada só preenche a seção final "Leitura e próximos passos" (marcador <!-- leitura -->).
create or replace function estudo_reverso.montar_relatorio(p_slug text, p_usuario int, p_desde timestamptz,
                                                           p_ate timestamptz default now())
returns text language plpgsql as $$
declare
  c        record;
  v_nome   text;
  t        record;
  r        record;
  md       text;
  n        int;
  dias     int;
  fmt_pct  text;
begin
  select id, nome, banca, data_prova into c from estudo_reverso.concursos where slug = p_slug;
  if c.id is null then raise exception 'Concurso % não existe', p_slug; end if;
  select coalesce(nome, email) into v_nome from estudo_reverso.usuarios where id = p_usuario;

  create temp table if not exists _rel_todas on commit drop as select * from estudo_reverso.v_respostas limit 0;
  alter table _rel_todas add column if not exists no_periodo boolean;
  truncate _rel_todas;
  insert into _rel_todas
  select r2.*, (r2.respondida_em > p_desde and r2.respondida_em <= p_ate)
  from estudo_reverso.v_respostas r2
  where r2.usuario_id = p_usuario and r2.concurso_id = c.id and r2.respondida_em <= p_ate;

  dias := case when c.data_prova is not null then c.data_prova - (p_ate at time zone 'America/Bahia')::date end;

  md := format(E'# Relatório de desempenho — %s\n\n**%s** · %s a %s%s\n\n',
               c.nome, v_nome,
               to_char(p_desde at time zone 'America/Bahia', 'DD/MM'), to_char(p_ate at time zone 'America/Bahia', 'DD/MM/YYYY'),
               case when dias > 0 then format(' · prova em %s dias', dias) else '' end);

  -- 1. Desempenho
  select count(*) filter (where no_periodo) as pn,
         count(*) filter (where no_periodo and resultado = 'Certo') as pc,
         count(*) filter (where no_periodo and resultado = 'Errado') as pe,
         count(*) filter (where no_periodo and resultado = 'Em branco') as pb,
         count(distinct rodada_id) filter (where no_periodo) as prod,
         round(avg(tempo_seg) filter (where no_periodo)) as ptempo,
         count(*) filter (where not no_periodo) as an,
         count(*) filter (where not no_periodo and resultado = 'Certo') as ac,
         count(*) as tn, count(*) filter (where resultado = 'Certo') as tc,
         count(*) filter (where resultado = 'Errado') as te, count(*) filter (where resultado = 'Em branco') as tb
    into t from _rel_todas;

  md := md || E'## 1. Desempenho\n\n| | Questões | Certas | Erradas | Em branco | Acerto |\n|---|---|---|---|---|---|\n'
           || format(E'| Neste período | %s | %s | %s | %s | %s |\n', t.pn, t.pc, t.pe, t.pb,
                     case when t.pn > 0 then round(100.0 * t.pc / t.pn) || '%' else '—' end)
           || format(E'| Acumulado | %s | %s | %s | %s | %s |\n\n', t.tn, t.tc, t.te, t.tb,
                     case when t.tn > 0 then round(100.0 * t.tc / t.tn) || '%' else '—' end)
           || format(E'%s rodada(s) no período%s.%s\n\n', t.prod,
                     case when t.ptempo is not null then format(', %s s por questão em média', t.ptempo) else '' end,
                     case when t.an >= 10 and t.pn > 0 then format(' Antes deste período o acerto era de %s%%.', round(100.0 * t.ac / t.an)) else '' end);

  -- 2. Por disciplina
  md := md || E'## 2. Por disciplina\n\n| Prova | Disciplina | Período | Acumulado | Situação |\n|---|---|---|---|---|\n';
  for r in
    select va.prova, va.disciplina,
           count(x.questao_id) filter (where x.no_periodo) as pn,
           count(x.questao_id) filter (where x.no_periodo and x.resultado = 'Certo') as pc,
           count(x.questao_id) as tn, count(x.questao_id) filter (where x.resultado = 'Certo') as tc
    from (select distinct prova, disciplina, disciplina_id from estudo_reverso.v_assuntos where concurso_id = c.id) va
    left join _rel_todas x on x.disciplina = va.disciplina and x.prova = va.prova
    group by va.prova, va.disciplina order by va.prova, va.disciplina
  loop
    md := md || format(E'| %s | %s | %s | %s | %s |\n', r.prova, r.disciplina,
            case when r.pn > 0 then format('%s/%s', r.pc, r.pn) else '—' end,
            case when r.tn > 0 then format('%s/%s (%s%%)', r.tc, r.tn, round(100.0 * r.tc / r.tn)) else '—' end,
            case when r.tn < 5 then 'Pouca amostra'
                 when 1.0 * r.tc / r.tn >= 0.8 then 'Forte'
                 when 1.0 * r.tc / r.tn >= 0.6 then 'Atenção'
                 else 'Fraco' end);
  end loop;
  md := md || E'\nSituação: Forte = 80% ou mais; Atenção = 60% a 79%; Fraco = abaixo de 60%; Pouca amostra = menos de 5 questões.\n\n';

  -- 3. Pontos fortes
  md := md || E'## 3. Pontos fortes\n\n';
  select string_agg(format('%s (%s%%)', d.disciplina, d.pct), '; ' order by d.pct desc) into v_nome
  from (select disciplina, round(100.0 * count(*) filter (where resultado = 'Certo') / count(*)) as pct
        from _rel_todas group by disciplina
        having count(*) >= 5 and 1.0 * count(*) filter (where resultado = 'Certo') / count(*) >= 0.8) d;
  if v_nome is not null then md := md || format(E'**Disciplinas fortes:** %s.\n\n', v_nome); end if;
  md := md || E'**Assuntos sem erro (2 ou mais questões):**\n\n';
  n := 0;
  for r in
    select codigo, assunto, count(*) as c from _rel_todas group by codigo, assunto
    having count(*) filter (where resultado <> 'Certo') = 0 and count(*) >= 2
    order by count(*) desc, codigo limit 8
  loop
    md := md || format(E'- %s %s (%s de %s)\n', r.codigo, r.assunto, r.c, r.c); n := n + 1;
  end loop;
  if n = 0 then md := md || E'- Ainda nenhum (cada assunto apareceu poucas vezes).\n'; end if;

  -- 4. A melhorar
  md := md || E'\n## 4. A melhorar\n\n';
  select string_agg(format('%s (%s%%)', d.disciplina, d.pct), '; ' order by d.pct) into v_nome
  from (select disciplina, round(100.0 * count(*) filter (where resultado = 'Certo') / count(*)) as pct
        from _rel_todas group by disciplina
        having count(*) >= 5 and 1.0 * count(*) filter (where resultado = 'Certo') / count(*) < 0.8) d;
  if v_nome is not null then md := md || format(E'**Disciplinas abaixo de 80%%:** %s.\n\n', v_nome); end if;
  md := md || E'**Assuntos com mais erros que acertos:**\n\n';
  n := 0;
  for r in
    select codigo, assunto, count(*) filter (where resultado = 'Certo') as c,
           count(*) filter (where resultado = 'Errado') as e, count(*) filter (where resultado = 'Em branco') as b
    from _rel_todas group by codigo, assunto
    having count(*) filter (where resultado <> 'Certo') >= count(*) filter (where resultado = 'Certo')
       and count(*) filter (where resultado <> 'Certo') > 0
    order by count(*) filter (where resultado <> 'Certo') desc, count(*) filter (where resultado = 'Certo'), codigo limit 10
  loop
    md := md || format(E'- %s %s: %s certa(s), %s errada(s)%s\n', r.codigo, r.assunto, r.c, r.e,
                       case when r.b > 0 then format(', %s em branco', r.b) else '' end);
    n := n + 1;
  end loop;
  if n = 0 then md := md || E'- Nenhum assunto com mais erros que acertos.\n'; end if;

  -- 5. Conhecimentos faltantes
  md := md || E'\n## 5. Conhecimentos faltantes\n\n**Conceitos que derrubaram questões** (erros / acertos no acumulado):\n\n';
  n := 0;
  for r in
    select co.nome, count(*) filter (where x.resultado <> 'Certo') as e, count(*) filter (where x.resultado = 'Certo') as c
    from _rel_todas x join estudo_reverso.questao_conceitos qc on qc.questao_id = x.questao_id
    join estudo_reverso.conceitos co on co.id = qc.conceito_id
    group by co.nome having count(*) filter (where x.resultado <> 'Certo') > 0
    order by 2 desc, 3, 1 limit 10
  loop
    md := md || format(E'- %s (%s / %s)\n', r.nome, r.e, r.c); n := n + 1;
  end loop;
  if n = 0 then md := md || E'- Nenhum conceito com erro.\n'; end if;

  md := md || E'\n**Assuntos do edital que ainda não apareceram:**\n\n';
  n := 0;
  for r in
    select va.prova, va.disciplina, count(*) as faltam,
           (select count(*) from estudo_reverso.v_assuntos v2 where v2.concurso_id = c.id and v2.disciplina_id = va.disciplina_id) as total,
           array_to_string((array_agg(va.assunto order by va.ordem))[1:3], '; ') as ex
    from estudo_reverso.v_assuntos va
    where va.concurso_id = c.id and not exists (select 1 from _rel_todas x where x.assunto_id = va.assunto_id)
    group by va.prova, va.disciplina, va.disciplina_id
    order by 1.0 * count(*) / nullif((select count(*) from estudo_reverso.v_assuntos v2 where v2.concurso_id = c.id and v2.disciplina_id = va.disciplina_id), 0) desc, va.prova
    limit 6
  loop
    md := md || format(E'- %s (%s): %s de %s assuntos. Ex.: %s\n', r.disciplina, r.prova, r.faltam, r.total, left(r.ex, 160));
    n := n + 1;
  end loop;
  if n = 0 then md := md || E'- Todos os assuntos do edital já apareceram pelo menos uma vez.\n'; end if;

  -- 6. Jurisprudência recente (só se houver)
  select count(*) filter (where no_periodo) as pn, count(*) filter (where no_periodo and resultado = 'Certo') as pc,
         count(*) as tn, count(*) filter (where resultado = 'Certo') as tc
    into r from _rel_todas where tema ilike 'Juris recente:%';
  if r.tn > 0 then
    md := md || format(E'\n## 6. Jurisprudência recente\n\nNo período: %s de %s. Acumulado: %s de %s (%s%%).\n',
                       r.pc, r.pn, r.tc, r.tn, round(100.0 * r.tc / r.tn));
  end if;

  md := md || E'\n## Leitura e próximos passos\n\n<!-- leitura -->\n';
  return md;
end $$;

create or replace function estudo_reverso.salvar_relatorio(p_slug text, p_usuario int, p_desde timestamptz,
                                                           p_ate timestamptz, p_conteudo text)
returns int language plpgsql as $$
declare
  v_c int := (select id from estudo_reverso.concursos where slug = p_slug);
  v_id int;
begin
  if v_c is null then raise exception 'Concurso % não existe', p_slug; end if;
  if length(coalesce(p_conteudo, '')) < 200 then raise exception 'Relatório vazio ou curto demais'; end if;
  insert into estudo_reverso.relatorios (concurso_id, usuario_id, periodo_inicio, periodo_fim,
                                         respostas, certas, erradas, brancos, conteudo)
  select v_c, p_usuario, p_desde, p_ate,
         count(*), count(*) filter (where resultado = 'Certo'), count(*) filter (where resultado = 'Errado'),
         count(*) filter (where resultado = 'Em branco'), p_conteudo
  from estudo_reverso.v_respostas r
  where r.usuario_id = p_usuario and r.concurso_id = v_c and r.respondida_em > p_desde and r.respondida_em <= p_ate
  on conflict (concurso_id, usuario_id, periodo_fim) do update set conteudo = excluded.conteudo
  returning id into v_id;
  return v_id;
end $$;
