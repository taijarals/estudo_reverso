-- PMPE 2026, 2º Tenente QOM, Clínica Geral (cargo 402) — Edital de Abertura 001/2026, Instituto AOCP.
-- Objetiva em 21/02/2027: 70 questões de 1 ponto, A a E, erro não desconta. Aprovação (item 10.1.4): 30% em cada
-- bloco (6, 6 e 9 pontos), 30% do total (21) e nenhuma disciplina zerada. A redação (30 pontos) fica fora do app.
-- Bloco mínimo da rodada proporcional: LP 3, HPE 1, GS 3, SP 1, CM 6 = 14 questões; 5 blocos = a prova inteira.
-- Rode ANTES de publicar o lib/db.py novo, que lê as colunas bloco e minimo_bloco.
alter table estudo_reverso.provas add column if not exists bloco text;
alter table estudo_reverso.provas add column if not exists minimo_bloco numeric;

insert into estudo_reverso.concursos (slug, nome, rotulo, cargo, banca, data_prova, pontos_total, minimo_total,
                                      penaliza_erro, criador_rodada, ordem)
values ('pmpe-medico-2026', 'PMPE 2026 — Oficial Médico', 'PMPE Médico', '2º Tenente QOM — Clínica Geral',
        'Instituto AOCP', '2027-02-21', 70, 21, false, 'proporcional', 5)
on conflict (slug) do nothing;

insert into estudo_reverso.provas (concurso_id, codigo, nome, itens, peso, minimo, ordem, bloco, minimo_bloco)
select c.id, v.codigo, v.nome, v.itens, 1, null, v.ordem, v.bloco, v.minimo_bloco
from estudo_reverso.concursos c,
     (values ('LP',  'Língua Portuguesa (Bloco I)',         15, 1, 'I',   6),
             ('HPE', 'História de Pernambuco (Bloco I)',     5, 2, 'I',   6),
             ('GS',  'Gestão de Saúde (Bloco II)',          15, 3, 'II',  6),
             ('SP',  'Saúde Pública (Bloco II)',             5, 4, 'II',  6),
             ('CM',  'Clínica Médica (Bloco III)',          30, 5, 'III', 9)) v(codigo, nome, itens, ordem, bloco, minimo_bloco)
where c.slug = 'pmpe-medico-2026'
on conflict (concurso_id, codigo) do update
  set nome = excluded.nome, itens = excluded.itens, ordem = excluded.ordem,
      bloco = excluded.bloco, minimo_bloco = excluded.minimo_bloco;

insert into estudo_reverso.disciplinas (prova_id, codigo, nome, proporcao, ordem)
select p.id, v.codigo, v.nome, 1, 1
from estudo_reverso.provas p
join estudo_reverso.concursos c on c.id = p.concurso_id and c.slug = 'pmpe-medico-2026'
join (values ('LP', '1', 'Língua Portuguesa'), ('HPE', '2', 'História de Pernambuco'), ('GS', '3', 'Gestão de Saúde'),
             ('SP', '4', 'Saúde Pública'), ('CM', '5', 'Clínica Médica')) v(prova, codigo, nome) on v.prova = p.codigo
on conflict (prova_id, codigo) do update set nome = excluded.nome;

-- Geração criada DESLIGADA. Para ligar, depois de revisar o primeiro lote:
--   update estudo_reverso.geracao_config set ativo = true, atualizado_em = now()
--    where concurso_id = (select id from estudo_reverso.concursos where slug = 'pmpe-medico-2026');
insert into estudo_reverso.geracao_config (concurso_id, ativo, por_dia)
select id, false, 42 from estudo_reverso.concursos where slug = 'pmpe-medico-2026'
on conflict (concurso_id) do nothing;

-- Depois de publicar o JSON no GitHub:
-- select estudo_reverso.importar_edital_json('https://raw.githubusercontent.com/taijarals/estudo_reverso/main/dados/editais/pmpe-medico-2026.json');
-- e, em seguida, o 016.
