-- ANPD 2026 — Especialista em Regulação de Proteção de Dados, Cargo 1: Formação Dados e Regulação.
-- Edital nº 1 - ANPD, de 18/12/2026 (DOU de 21/12/2026), Cebraspe. Prova objetiva e discursiva em 18/04/2027.
-- Objetivas: itens Certo/Errado, um erro anula um acerto (item 8.11.2). P1 (básicos) 50 itens, P2 (específicos) 70.
-- Eliminação (8.11.4): NP1 < 10, NP2 < 21 ou NP1 + NP2 < 36. A discursiva (40 pontos, peso 3) fica fora do app.
-- Rodada proporcional: mdc(50, 70) = 10, então o bloco é P1 5 + P2 7 = 12 questões (1/10 da prova).
insert into estudo_reverso.concursos (slug, nome, rotulo, cargo, banca, data_prova, pontos_total, minimo_total,
                                      penaliza_erro, criador_rodada, ordem)
values ('anpd-2026', 'ANPD 2026', 'ANPD-26', 'Especialista em Regulação de Proteção de Dados — Dados e Regulação',
        'Cebraspe', '2027-04-18', 120, 36, true, 'proporcional', 6)
on conflict (slug) do nothing;

insert into estudo_reverso.provas (concurso_id, codigo, nome, itens, peso, minimo, ordem)
select c.id, v.codigo, v.nome, v.itens, 1, v.minimo, v.ordem
from estudo_reverso.concursos c,
     (values ('P1', 'Conhecimentos Básicos', 50, 10, 1),
             ('P2', 'Conhecimentos Específicos (Dados e Regulação)', 70, 21, 2)) v(codigo, nome, itens, minimo, ordem)
where c.slug = 'anpd-2026'
on conflict (concurso_id, codigo) do update
  set nome = excluded.nome, itens = excluded.itens, minimo = excluded.minimo, ordem = excluded.ordem;

-- Proporção dentro de cada prova: o edital não diz quantos itens cada disciplina tem. Estimativa pelo tamanho
-- do conteúdo e pelo foco do órgão (proteção de dados pesa mais na P1).
insert into estudo_reverso.disciplinas (prova_id, codigo, nome, proporcao, ordem)
select p.id, v.codigo, v.nome, v.proporcao, v.ordem
from estudo_reverso.provas p
join estudo_reverso.concursos c on c.id = p.concurso_id and c.slug = 'anpd-2026'
join (values ('P1', 'P1.1', 'Língua Portuguesa', 0.20, 1),
             ('P1', 'P1.2', 'Ética Pública e Responsabilidade Profissional', 0.10, 2),
             ('P1', 'P1.3', 'Noções de Regulação e Agências Reguladoras', 0.20, 3),
             ('P1', 'P1.4', 'Noções de Direito Administrativo', 0.20, 4),
             ('P1', 'P1.5', 'Proteção de Dados Pessoais, Crianças e Adolescentes no Ambiente Digital e Plataformas Digitais', 0.30, 5),
             ('P2', 'P2.1', 'Estatística, Programação e Análise de Dados', 0.25, 1),
             ('P2', 'P2.2', 'Aprendizado de Máquina e Inteligência Artificial', 0.25, 2),
             ('P2', 'P2.3', 'Ciência de Dados', 0.20, 3),
             ('P2', 'P2.4', 'Economia', 0.15, 4),
             ('P2', 'P2.5', 'Regulação', 0.15, 5)) v(prova, codigo, nome, proporcao, ordem) on v.prova = p.codigo
on conflict (prova_id, codigo) do update set nome = excluded.nome, proporcao = excluded.proporcao, ordem = excluded.ordem;

-- 60 questões novas por dia (5 blocos de 12). Criada DESLIGADA; ligar depois do primeiro lote:
--   update estudo_reverso.geracao_config set ativo = true, atualizado_em = now()
--    where concurso_id = (select id from estudo_reverso.concursos where slug = 'anpd-2026');
insert into estudo_reverso.geracao_config (concurso_id, ativo, por_dia)
select id, false, 60 from estudo_reverso.concursos where slug = 'anpd-2026'
on conflict (concurso_id) do nothing;

-- Depois de publicar o JSON no GitHub:
-- select estudo_reverso.importar_edital_json('https://raw.githubusercontent.com/taijarals/estudo_reverso/main/dados/editais/anpd-2026.json');
-- e, em seguida, o 018.
