-- Importação do repositório taijarals/cgu_questoes (fase de transição:
-- enquanto as rodadas são feitas no chat e salvas como planilha no GitHub).
-- Idempotente: pode rodar quantas vezes quiser.
create extension if not exists http with schema extensions;

alter table estudo_reverso.frases
  add constraint frases_assunto_numero_key unique (assunto_id, numero);

-- Leitor de CSV (RFC 4180: aspas, vírgulas e quebras de linha dentro de campos)
create or replace function estudo_reverso.csv_linhas(txt text)
returns setof text[] language plpgsql immutable as $$
declare
  c text; campo text := ''; linha text[] := '{}';
  aspas boolean := false; aspa_pendente boolean := false;
begin
  foreach c in array regexp_split_to_array(txt, '') loop
    if aspa_pendente then
      aspa_pendente := false;
      if c = '"' then campo := campo || '"'; continue; end if;
      aspas := false;
    end if;
    if aspas then
      if c = '"' then aspa_pendente := true; else campo := campo || c; end if;
    elsif c = '"' then aspas := true;
    elsif c = ',' then linha := linha || campo; campo := '';
    elsif c = E'\n' then linha := linha || campo; return next linha; linha := '{}'; campo := '';
    elsif c <> E'\r' then campo := campo || c;
    end if;
  end loop;
  if campo <> '' or coalesce(array_length(linha, 1), 0) > 0 then
    return next linha || campo;
  end if;
end $$;

create or replace function estudo_reverso.baixar(url text)
returns text language plpgsql as $$
declare r record;
begin
  select status, content into r from extensions.http_get(url);
  if r.status <> 200 then raise exception 'Falha ao baixar % (HTTP %)', url, r.status; end if;
  return r.content;
end $$;

create or replace function estudo_reverso.importar_cgu_questoes()
returns text language plpgsql as $$
declare
  base constant text := 'https://raw.githubusercontent.com/taijarals/cgu_questoes/main/';
  v_con smallint; l text[]; v_disc int; v_ass int; v_sub int; v_rod int; v_q bigint;
  n_q int := 0; n_r int := 0; n_f int := 0; atual text; m text[];
begin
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
    insert into estudo_reverso.rodadas (concurso_id, codigo, data, origem, status)
    values (v_con, l[1], case when l[2] ~ '^\d{2}/\d{2}/\d{4}$' then to_date(l[2], 'DD/MM/YYYY') end,
            'importada', 'concluida')
    on conflict (concurso_id, codigo) do update set data = coalesce(excluded.data, estudo_reverso.rodadas.data)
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
      insert into estudo_reverso.frases (assunto_id, numero, texto) values (v_ass, m[1]::int, m[2])
      on conflict (assunto_id, numero) do update set texto = excluded.texto;
      n_f := n_f + 1;
    end if;
  end loop;

  return format('%s questões, %s respostas, %s frases', n_q, n_r, n_f);
end $$;

revoke all on function estudo_reverso.importar_cgu_questoes() from public, anon, authenticated;
revoke all on function estudo_reverso.baixar(text) from public, anon, authenticated;
