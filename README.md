# 🔁 Estudo Reverso

Painel de desempenho e revisão das rodadas de questões, no método de **estudo reverso**: fazer questões
para descobrir o que estudar. Acerto = domino; erro = recalibrar; em branco = lacuna.

Feito em **Streamlit**, com os dados no **Supabase** (Postgres), no schema `estudo_reverso`.

## Como funciona

O app mostra **o mesmo painel de sempre** (`painel/index.html` e `painel/revisao.js`), sem mudar nada do visual.
O que mudou é a origem dos dados:

- O Streamlit (`app.py`) lê o banco e entrega ao painel os assuntos, o histórico, os subitens e as marcações de revisão.
- A caixinha **revisada** grava direto no banco (tabela `revisoes`), então vale em qualquer aparelho.
- A ponte entre o painel e o Streamlit está em `painel/ponte.js`.
- Em **Revisar**, o botão **Prompt para revisar com IA** copia ou baixa um texto com as questões filtradas (ou todas as
  pendentes), em partes de até 30, para estudar uma a uma em qualquer IA. O texto do prompt está em `questoes/prompt.js`.
- Ao abrir, o app busca no GitHub as rodadas novas do `cgu_questoes` (no máximo uma vez por hora). O botão
  **Recarregar dados** do painel força essa busca na hora.

## Login e usuários

- Entrada com **e-mail e senha do Supabase Auth** (tela em `login/`, que guarda a sessão no navegador). Só entra quem está na tabela `usuarios` com `ativo = true`.
- Na tela de login há "Esqueci minha senha" e "Primeiro acesso". Para os links de e-mail voltarem ao app, inclua `https://estudoreverso.streamlit.app` em Supabase → Authentication → URL Configuration → Redirect URLs.
- O e-mail em `admin_email` (secrets) vira o admin no primeiro login e fica com os dados que já existiam.
- O admin libera e bloqueia e-mails na página **Usuários** (link no topo do painel).
- Cada pessoa vê só as próprias rodadas, questões, respostas, revisões e frases. O edital é compartilhado.

## Banco de dados

Os scripts estão em `sql/` e já foram aplicados no projeto `banco_estudo`:

- `001_schema.sql`: tabelas. O modelo atende vários concursos (`concursos → provas → disciplinas → assuntos → subitens`)
  e já está pronto para responder rodadas dentro do app (`rodadas.origem/status`, `respostas` separadas de `questoes`).
- `002_views.sql`: `v_questoes`, `v_prioridades` (mesma conta de "pontos em jogo" do painel antigo) e `v_subitens`.
- `004_usuarios.sql`: tabela `usuarios`, `usuario_id` em `rodadas` e `frases`, views por usuário.
- `012_rodada_por_concurso.sql`: cada concurso tem o seu criador de rodada (`concursos.criador_rodada`).
  `padrao` é o sorteio de sempre (CGU, DPE RN, SEFAZ); `proporcional` monta a rodada na proporção da prova real
  (SAEB: blocos de 20 com LP 2, as outras Gerais 1 cada e as Específicas 3 cada). `criar_rodada` só encaminha.
- `015_pmpe_medico_estrutura.sql` e `016_pmpe_medico_incidencia.sql`: PMPE Médico (AOCP), com mínimo por bloco de disciplinas
  (`provas.bloco` e `provas.minimo_bloco`). Rode o 015 antes de publicar o código.
- `003_importacao.sql`: função `importar_cgu_questoes()`, que busca no GitHub o edital, o histórico e as frases do
  repositório `taijarals/cgu_questoes` e atualiza o banco sem duplicar nada e sem apagar as revisões.

Todas as tabelas têm RLS ligado e nenhuma policy: a API pública do Supabase não enxerga nada. O app conecta direto
no Postgres pelo servidor do Streamlit.

## Publicar no Streamlit Community Cloud

1. Em [share.streamlit.io](https://share.streamlit.io), **Create app** → repositório `taijarals/estudo_reverso`,
   branch `main`, arquivo `app.py`.
2. Em **Advanced settings → Secrets**, cole (trocando os valores):

   ```toml
   [database]
   url = "postgresql://postgres.SEU_PROJETO:SUA_SENHA@aws-0-us-east-1.pooler.supabase.com:5432/postgres"

   app_password = "uma-senha-para-abrir-o-app"   # opcional
   ```

   A `url` está no Supabase: projeto **banco_estudo** → botão **Connect** → **Session pooler**.
   Troque `[YOUR-PASSWORD]` pela senha do banco (se não lembrar, dá para redefinir em
   *Project Settings → Database*).
3. **Deploy**.

## Rodar no computador

```bash
pip install -r requirements.txt
cp .streamlit/secrets.toml.example .streamlit/secrets.toml   # e preencha
streamlit run app.py
```

## Próximos passos (o banco já está pronto para eles)

- Fazer as rodadas dentro do app (as tabelas já estão prontas).
- Cadastrar outros concursos (SEFAZ etc.): é só inserir o concurso e o edital.
