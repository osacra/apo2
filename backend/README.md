# Backend Java — API APO2 baseada no ZTF_J2EE

O backend usa o Router declarativo do ZTF_J2EE. Além da rota técnica `GET /api/health`, o recorte atual implementa cadastro/listagem de motoristas e criação/consulta de solicitações de liberação, com persistência PostgreSQL via JDBC.

## Dependências locais

- JDK 21.
- O ZIP ZTF_J2EE disponibilizado pelo professor, extraído localmente. A fonte do framework não é copiada para este repositório público; o build recebe seu caminho por `ZTF_FRAMEWORK_HOME`.
- Tomcat 9, que implementa Servlet 4 (`javax.servlet`). Tomcat 10 usa outro namespace e não serve para este framework.
- Node.js/npm para gerar os assets React/Vite incluídos no WAR; `curl` e Python 3 para os testes HTTP.
- PostgreSQL isolado e credenciais de teste locais para executar as rotas de domínio.

## Compilar

Em Bash, Git Bash ou WSL:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
backend/scripts/build-war.sh
```

O resultado é `backend/build/apo2.war` (ignorado pelo Git). O script compila todas as fontes Java de `backend/src/main/java` junto com a classe base do framework. A aplicação gerada inclui somente as bibliotecas Java do ZIP e os arquivos de configuração/rotas do APO2; não inclui JSPs, rotas ou configuração demonstrativas do framework.

`config.example.json` usa o perfil `pgsql` e não contém senha de banco real. O `Router` chama `DatabaseProvisioner.checkAndProvision()` antes de despachar cada requisição; com esse perfil PostgreSQL, o provisionador ZTF informa `skipped_non_mysql` e não cria tabelas APO2. As rotas de domínio abrem conexões independentemente pelas variáveis de ambiente `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` e `PGPASSWORD` (porta padrão 5432; senha vazia permitida quando não definida). Nunca versione credenciais.

## Persistência e migration

A migration versionada está em `db/migrations/V1__motoristas_e_solicitacoes.sql` e cria `motoristas`, `solicitacoes_liberacao` e `apo2_schema_migrations`, com PK/FK, CPF único, datas, finalidade obrigatória e status restrito a `SOLICITADA`. Ela **não** é executada automaticamente pelo ZTF nem pela aplicação. O script de aplicação consulta a versão registrada e pode ser repetido com segurança; use-o somente contra um banco isolado apropriado:

```sh
export PGHOST=127.0.0.1 PGPORT=5432 PGDATABASE=apo2_test PGUSER=apo2
# Configure PGPASSWORD localmente pelo mecanismo de credenciais disponível.
backend/scripts/migrate-postgres.sh
```

A senha deve ser fornecida localmente por `PGPASSWORD`/mecanismo seguro do cliente PostgreSQL; não a coloque na linha de comando nem em arquivos versionados.

## Endpoints implementados

- `GET /api/motoristas`: envelope ZTF success com `data` array de `{id,nome,cpf}`.
- `POST /api/motoristas`: aceita `{ "nome": "...", "cpf": "..." }`, normaliza CPF a dígitos e cria com HTTP 201. Nome é obrigatório, CPF precisa ter 11 dígitos e conter somente dígitos/pontuação padrão; não há validação de checksum.
- `POST /api/solicitacoes-liberacao`: aceita `{ "motoristaId": 1, "finalidade": "..." }`, exige motorista existente e finalidade com ao menos 3 caracteres, salva status `SOLICITADA` e responde HTTP 201.
- `GET /api/solicitacoes-liberacao/{id}`: devolve o mesmo formato persistido; ID inexistente responde envelope JSON HTTP 404.

Este recorte não decide aprovação e não implementa R01–R05, histórico, veículo, transportadora, autenticação ou tenant.

## Teste HTTP isolado

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
backend/scripts/smoke-http.sh
```

O teste cria uma instância Tomcat temporária em uma porta livre, implanta o WAR, verifica que `GET /api/health` retorna HTTP 200 e envelope JSON, e confirma que `/api/consulta-direta` do exemplo responde HTTP 404. Ele não integra o smoke de domínio/PostgreSQL.

Para testar os endpoints de domínio ponta a ponta, incluindo migration, persistência, códigos HTTP e consumo real da lista React/Axios via Chromium (quando instalado), configure Tomcat/PostgreSQL isolados e execute:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
export PGHOST=127.0.0.1 PGPORT=5432 PGDATABASE=apo2_test PGUSER=apo2
# Configure PGPASSWORD localmente pelo mecanismo de credenciais disponível.
export APO2_ALLOW_DB_TESTS=yes
backend/scripts/smoke-domain.sh
```

O smoke exige o opt-in `APO2_ALLOW_DB_TESTS=yes` e um nome de banco terminado em `_test`, aplica V1, compila e executa `Apo2ValidationTest`/`Apo2PostgresRepositoryTest`, inicia Tomcat temporário, cria dados sintéticos e os remove ao terminar. Ele valida HTTP 201/200/400/404/409, round-trip persistido com `SOLICITADA`, assets estáticos e, se Chromium estiver disponível, a listagem carregada pelo React/Axios contra o endpoint real.

## Probe legado JDBC/PostgreSQL

O probe existente `backend/scripts/test-postgres.sh` testa a conexão PostgreSQL estática do framework em uma tabela temporária dentro de uma transação. Execute-o apenas contra banco isolado, conforme a seção do próprio script; ele não exercita os repositories APO2 e não aplica a migration. A API APO2 não usa `DBConnection.getStaticConnection()` nem `new DBConnection()`.
