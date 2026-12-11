-- DPE RN 2026 (Defensor Público Substituto) — Edital nº 1, de 1º/12/2026, Cebraspe.
-- Prova objetiva: 100 questões de múltipla escolha, 4 grupos de 25, 0,10 ponto cada (10 pontos), mínimo 6,00.
-- No Estudo Reverso as contas são em questões: 100 no total, mínimo 60.
-- (Os assuntos de cada disciplina entram em outro script, a partir do conteúdo programático.)
update estudo_reverso.concursos
   set nome = 'DPE RN 2026', cargo = 'Defensor Público Substituto', banca = 'Cebraspe',
       pontos_total = 100, minimo_total = 60
 where slug = 'dpe-rn-2026';

insert into estudo_reverso.provas (concurso_id, codigo, nome, itens, peso, minimo, ordem)
select c.id, v.codigo, v.nome, 25, 1, null, v.ordem
from estudo_reverso.concursos c,
     (values ('G1', 'Grupo I — Constitucional, Administrativo e Princípios Institucionais da DP', 1),
             ('G2', 'Grupo II — Penal, Processual Penal e Execução Penal', 2),
             ('G3', 'Grupo III — Civil, Processual Civil e Consumidor', 3),
             ('G4', 'Grupo IV — Direitos Humanos, Difusos e Coletivos, Criança e Adolescente', 4)) v(codigo, nome, ordem)
where c.slug = 'dpe-rn-2026'
on conflict (concurso_id, codigo) do update set nome = excluded.nome, itens = excluded.itens, ordem = excluded.ordem;

insert into estudo_reverso.disciplinas (prova_id, codigo, nome, proporcao, ordem)
select p.id, v.codigo, v.nome, 1.0/3, v.ordem
from estudo_reverso.provas p
join estudo_reverso.concursos c on c.id = p.concurso_id and c.slug = 'dpe-rn-2026'
join (values ('G1', 'G1.1', 'Direito Constitucional', 1),
             ('G1', 'G1.2', 'Direito Administrativo', 2),
             ('G1', 'G1.3', 'Princípios Institucionais da Defensoria Pública', 3),
             ('G2', 'G2.1', 'Direito Penal', 1),
             ('G2', 'G2.2', 'Direito Processual Penal', 2),
             ('G2', 'G2.3', 'Execução Penal', 3),
             ('G3', 'G3.1', 'Direito Civil', 1),
             ('G3', 'G3.2', 'Direito Processual Civil', 2),
             ('G3', 'G3.3', 'Direito do Consumidor', 3),
             ('G4', 'G4.1', 'Direitos Humanos', 1),
             ('G4', 'G4.2', 'Direitos Difusos e Coletivos', 2),
             ('G4', 'G4.3', 'Direito da Criança e do Adolescente', 3)) v(prova, codigo, nome, ordem)
  on v.prova = p.codigo
on conflict (prova_id, codigo) do update set nome = excluded.nome, ordem = excluded.ordem;
