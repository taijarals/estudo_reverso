# 🔁 Estudo Reverso

Painel de desempenho e revisão das rodadas de questões, no método de **estudo reverso**: fazer questões
para descobrir o que estudar. Acerto = domino; erro = recalibrar; em branco = lacuna.

Feito em **Streamlit**, com os dados no **Supabase** (Postgres), no schema `estudo_reverso`.

## Telas

| Tela | O que mostra |
|---|---|
| 📊 Painel | Aproveitamento líquido, precisão, projeção na objetiva, situação de cada prova frente ao mínimo, evolução por rodada e prioridade por assunto. Tocar num assunto abre a revisão dele. |
| 📝 Revisão | Por assunto: erradas e em branco (e, se quiser, as certas), com a caixinha **Revisada**, os subitens do edital e as frases de fixação. |
| 🧭 Subitens | Subitens nunca cobrados e subitens com erros ou brancos. |
| 🎧 Frases | Todas as frases de fixação, com busca. |
| 🔄 Dados | Rodadas carregadas e o botão **Atualizar do GitHub**. |

## Banco de dados

Os scripts estão em `sql/` e já foram aplicados no projeto `banco_estudo`:

- `001_schema.sql`: tabelas. O modelo atende vários concursos (`concursos → provas → disciplinas → assuntos → subitens`)
  e já está pronto para responder rodadas dentro do app (`rodadas.origem/status`, `respostas` separadas de `questoes`).
- `002_views.sql`: `v_questoes`, `v_prioridades` (mesma conta de "pontos em jogo" do painel antigo) e `v_subitens`.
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

## Próximos passos

- Fazer as rodadas dentro do app (as tabelas já estão prontas).
- Cadastrar outros concursos (SEFAZ etc.): é só inserir o concurso e o edital.
