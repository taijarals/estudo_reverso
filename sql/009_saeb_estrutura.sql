-- SAEB 2026 (Especialista em Políticas Públicas e Gestão Governamental) — Edital SAEB nº 04/2026, Cesgranrio.
-- Provas objetivas em 10/01/2027: 40 questões de Conhecimentos Gerais (1 ponto) e 60 de Conhecimentos
-- Específicos (2 pontos) = 160 pontos; habilitado com 112 pontos no conjunto (sem mínimo por prova).
-- Cada disciplina vira uma "prova" no Estudo Reverso, porque as disciplinas têm número de questões e peso
-- diferentes. Os assuntos entram por importar_edital_json (dados/editais/saeb-2026.json).
update estudo_reverso.concursos
   set nome = 'SAEB 2026', cargo = 'Especialista em Políticas Públicas e Gestão Governamental',
       banca = 'Cesgranrio', data_prova = '2027-01-10', pontos_total = 160, minimo_total = 112
 where slug = 'saeb-2026';

insert into estudo_reverso.provas (concurso_id, codigo, nome, itens, peso, minimo, ordem)
select c.id, v.codigo, v.nome, v.itens, v.peso, null, v.ordem
from estudo_reverso.concursos c,
     (values ('LP',  'Língua Portuguesa (Conhecimentos Gerais)', 10, 1, 1),
             ('DC',  'Direito Constitucional (Conhecimentos Gerais)', 5, 1, 2),
             ('DA',  'Direito Administrativo (Conhecimentos Gerais)', 5, 1, 3),
             ('AP',  'Administração Pública (Conhecimentos Gerais)', 5, 1, 4),
             ('EIP', 'Ética e Integridade Pública (Conhecimentos Gerais)', 5, 1, 5),
             ('DCD', 'Democracia, Cidadania, Diversidade e Igualdade racial e de gênero (Conhecimentos Gerais)', 5, 1, 6),
             ('EC',  'Economia (Conhecimentos Gerais)', 5, 1, 7),
             ('GG',  'Gestão Governamental (Conhecimentos Específicos)', 15, 2, 8),
             ('PGE', 'Planejamento e Gestão Estratégica (Conhecimentos Específicos)', 15, 2, 9),
             ('PP',  'Políticas Públicas (Conhecimentos Específicos)', 15, 2, 10),
             ('FP',  'Finanças Públicas (Conhecimentos Específicos)', 15, 2, 11)) v(codigo, nome, itens, peso, ordem)
where c.slug = 'saeb-2026'
on conflict (concurso_id, codigo) do update
  set nome = excluded.nome, itens = excluded.itens, peso = excluded.peso, ordem = excluded.ordem;

insert into estudo_reverso.disciplinas (prova_id, codigo, nome, proporcao, ordem)
select p.id, v.codigo, v.nome, 1, 1
from estudo_reverso.provas p
join estudo_reverso.concursos c on c.id = p.concurso_id and c.slug = 'saeb-2026'
join (values ('LP', '1', 'Língua Portuguesa'), ('DC', '2', 'Direito Constitucional'),
             ('DA', '3', 'Direito Administrativo'), ('AP', '4', 'Administração Pública'),
             ('EIP', '5', 'Ética e Integridade Pública'),
             ('DCD', '6', 'Democracia, Cidadania, Diversidade e Igualdade racial e de gênero'),
             ('EC', '7', 'Economia'), ('GG', '8', 'Gestão Governamental'),
             ('PGE', '9', 'Planejamento e Gestão Estratégica'), ('PP', '10', 'Políticas Públicas'),
             ('FP', '11', 'Finanças Públicas')) v(prova, codigo, nome)
  on v.prova = p.codigo
on conflict (prova_id, codigo) do update set nome = excluded.nome;

-- depois de publicar o JSON no GitHub:
-- select estudo_reverso.importar_edital_json('https://raw.githubusercontent.com/taijarals/estudo_reverso/main/dados/editais/saeb-2026.json');
