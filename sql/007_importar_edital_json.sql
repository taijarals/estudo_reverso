-- Carrega assuntos e subitens de um edital a partir de um JSON (dados/editais/<concurso>.json no repositório).
-- As provas e disciplinas do concurso precisam existir antes. Idempotente.
alter table estudo_reverso.assuntos add column if not exists descricao text;

create or replace function estudo_reverso.importar_edital_json(p_url text)
returns text language plpgsql as $$
declare
  j json := estudo_reverso.baixar(p_url)::json;
  v_con smallint; a json; s json; v_disc int; v_ass int; n_a int := 0; n_s int := 0;
begin
  select id into v_con from estudo_reverso.concursos where slug = j->>'concurso';
  if v_con is null then raise exception 'Concurso % não existe', j->>'concurso'; end if;
  for a in select * from json_array_elements(j->'assuntos') loop
    select d.id into v_disc from estudo_reverso.disciplinas d
      join estudo_reverso.provas p on p.id = d.prova_id
     where p.concurso_id = v_con and d.codigo = a->>'disciplina';
    if v_disc is null then raise exception 'Disciplina % não existe', a->>'disciplina'; end if;
    insert into estudo_reverso.assuntos (disciplina_id, codigo, nome, ordem, descricao)
    values (v_disc, a->>'codigo', a->>'nome', (a->>'ordem')::int, a->>'texto')
    on conflict (disciplina_id, codigo) do update
      set nome = excluded.nome, ordem = excluded.ordem, descricao = excluded.descricao
    returning id into v_ass;
    n_a := n_a + 1;
    for s in select * from json_array_elements(coalesce(a->'subitens', '[]'::json)) loop
      insert into estudo_reverso.subitens (assunto_id, codigo, texto) values (v_ass, s->>'codigo', s->>'texto')
      on conflict (assunto_id, codigo) do update set texto = excluded.texto;
      n_s := n_s + 1;
    end loop;
  end loop;
  return format('%s assuntos, %s subitens', n_a, n_s);
end $$;

revoke all on function estudo_reverso.importar_edital_json(text) from public, anon, authenticated;
