-- Estudo Reverso — schema principal
-- Preparado para vários concursos e para, no futuro, responder rodadas dentro do app.
create schema if not exists estudo_reverso;

-- ---------- Edital ----------
create table estudo_reverso.concursos (
  id          smallint generated always as identity primary key,
  slug        text not null unique,
  nome        text not null,
  cargo       text,
  banca       text,
  data_prova  date,
  pontos_total numeric,
  minimo_total numeric,
  ativo       boolean not null default true,
  criado_em   timestamptz not null default now()
);

create table estudo_reverso.provas (
  id          smallint generated always as identity primary key,
  concurso_id smallint not null references estudo_reverso.concursos(id) on delete cascade,
  codigo      text not null,             -- P1, P2, P3
  nome        text not null,
  itens       int not null,              -- itens na prova real
  peso        numeric not null default 1,
  minimo      numeric,                   -- mínimo eliminatório (pontos)
  ordem       int not null default 0,
  unique (concurso_id, codigo)
);

create table estudo_reverso.disciplinas (
  id          int generated always as identity primary key,
  prova_id    smallint not null references estudo_reverso.provas(id) on delete cascade,
  codigo      text not null,             -- P1.1
  nome        text not null,
  proporcao   numeric,                   -- fatia da prova nas rodadas (0–1)
  ordem       int not null default 0,
  unique (prova_id, codigo)
);

create table estudo_reverso.assuntos (
  id            int generated always as identity primary key,
  disciplina_id int not null references estudo_reverso.disciplinas(id) on delete cascade,
  codigo        text not null,           -- P1.1.1
  nome          text not null,
  ordem         int not null default 0,
  unique (disciplina_id, codigo)
);

create table estudo_reverso.subitens (
  id         int generated always as identity primary key,
  assunto_id int not null references estudo_reverso.assuntos(id) on delete cascade,
  codigo     text not null,              -- P1.1.1.1
  texto      text not null,
  unique (assunto_id, codigo)
);

-- ---------- Rodadas e questões ----------
create table estudo_reverso.rodadas (
  id           int generated always as identity primary key,
  concurso_id  smallint not null references estudo_reverso.concursos(id) on delete cascade,
  codigo       text not null,            -- R01
  data         date,
  modalidade   text,                     -- 20, 50, 85, 20-P3 ...
  origem       text not null default 'importada'
               check (origem in ('importada', 'chat', 'app')),
  status       text not null default 'concluida'
               check (status in ('rascunho', 'em_andamento', 'concluida')),
  criada_em    timestamptz not null default now(),
  concluida_em timestamptz,
  unique (concurso_id, codigo)
);

create table estudo_reverso.questoes (
  id          bigint generated always as identity primary key,
  rodada_id   int not null references estudo_reverso.rodadas(id) on delete cascade,
  numero      int not null,
  assunto_id  int not null references estudo_reverso.assuntos(id),
  subitem_id  int references estudo_reverso.subitens(id),
  tema        text,
  enunciado   text not null,
  gabarito    char(1) not null check (gabarito in ('C', 'E')),
  explicacao  text,                      -- comentário do gabarito (uso futuro)
  observacao  text,
  unique (rodada_id, numero)
);
create index on estudo_reverso.questoes (assunto_id);
create index on estudo_reverso.questoes (subitem_id);

-- Resposta separada da questão: permite responder no app depois.
create table estudo_reverso.respostas (
  questao_id    bigint primary key references estudo_reverso.questoes(id) on delete cascade,
  resposta      char(1) not null check (resposta in ('C', 'E', 'B')),
  respondida_em timestamptz not null default now(),
  tempo_seg     int
);

-- ---------- Revisão ----------
create table estudo_reverso.revisoes (
  questao_id  bigint primary key references estudo_reverso.questoes(id) on delete cascade,
  revisada_em timestamptz not null default now(),
  nota        text
);

create table estudo_reverso.frases (
  id         int generated always as identity primary key,
  assunto_id int not null references estudo_reverso.assuntos(id) on delete cascade,
  numero     int not null,
  texto      text not null,
  criada_em  timestamptz not null default now()
);
create index on estudo_reverso.frases (assunto_id);

-- RLS ligado e sem policies: a API pública não lê nada.
-- O app conecta direto ao Postgres pelo servidor (Streamlit), que não passa pelo RLS.
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'estudo_reverso' loop
    execute format('alter table estudo_reverso.%I enable row level security', t);
  end loop;
end $$;
