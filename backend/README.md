# Backend Java — provas iniciais de integração

O módulo contém a primeira rota do APO2 baseada no ZTF_J2EE: `GET /api/health`. Ela usa `controllers.Controller`, `JsonResponse` e o Router declarativo do professor. A rota não acessa banco, não autentica usuários e não representa uma funcionalidade de negócio.

## Dependências locais

- JDK 21.
- O ZIP ZTF_J2EE disponibilizado pelo professor, extraído localmente. A fonte do framework não é copiada para este repositório público; o build recebe seu caminho por `ZTF_FRAMEWORK_HOME`.
- Tomcat 9, que implementa Servlet 4 (`javax.servlet`). Tomcat 10 usa outro namespace e não serve para este framework.
- `curl` e Python 3 para o teste HTTP.
- PostgreSQL isolado e credenciais de teste locais para o probe JDBC opcional.

## Compilar

Em Bash, Git Bash ou WSL:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
backend/scripts/build-war.sh
```

O resultado é `backend/build/apo2.war` (ignorado pelo Git). O script compila o código do framework junto com o controller APO2. A aplicação gerada inclui somente as bibliotecas Java do ZIP e os arquivos de configuração/rotas do APO2; não inclui JSPs, rotas ou configuração demonstrativas do framework.

`config.example.json` usa o perfil `pgsql` e não contém senha de banco real. Para um arquivo local personalizado, defina `APO2_CONFIG_FILE=/caminho/para/config.json` antes de compilar. Nunca versione credenciais nem um pepper de produção.

## Teste HTTP isolado

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
backend/scripts/smoke-http.sh
```

O teste cria uma instância Tomcat temporária em uma porta livre, implanta o WAR, verifica que `GET /api/health` retorna HTTP 200 e o envelope JSON, e confirma que a rota `/api/consulta-direta` do exemplo responde HTTP 404. Depois encerra o processo e remove os arquivos temporários.

## Probe JDBC/PostgreSQL

O teste compila o framework e `PostgresSmokeTest`, configura o perfil `pgsql` com variáveis de ambiente e conecta ao banco indicado. Use exclusivamente um banco isolado de teste:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
export PGHOST="127.0.0.1"
export PGPORT="5432"
export PGDATABASE="apo2_test"
export PGUSER="apo2_test"
# Defina PGPASSWORD localmente apenas se o banco isolado exigir senha.
backend/scripts/test-postgres.sh
```

O probe cria uma tabela temporária dentro de uma transação, executa INSERT/SELECT parametrizados e confirma que `ROLLBACK` removeu a tabela. Ele não cria ou altera tabelas persistentes. `PGHOST`, `PGPORT`, `PGDATABASE` e `PGUSER` são obrigatórios; `PGPASSWORD` é opcional e não deve ser versionado. Em uma execução isolada com PostgreSQL 16.15, o teste do driver `postgresql-42.7.4.jar` passou.

O caminho testado é `DBConnection.getStaticConnection()` do framework. O construtor legado `new DBConnection()` ainda monta URL e driver MySQL, e o mapa estático mantém uma conexão por perfil, sem pool real por requisição. Portanto, esta prova não valida o provisionador MySQL do exemplo, migrações versionadas, CRUD durável, concorrência ou adequação para produção.

## Estado

A rota HTTP de domínio ainda é somente health/status. A tela React/Vite e o cliente Axios técnicos já estão no WAR; os fluxos de domínio, persistência PostgreSQL do domínio, autenticação, autorização multiempresa e regras do TCC ainda não foram implementados. O recorte acadêmico mínimo está descrito em [`docs/escopo-academico.md`](../docs/escopo-academico.md). O Router do APO2 não herda endpoints SQL de demonstração.
