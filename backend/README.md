# Backend Java — primeira prova de integração

O módulo contém a primeira rota do APO2 baseada no ZTF_J2EE: `GET /api/health`. Ela usa `controllers.Controller`, `JsonResponse` e o Router declarativo do professor. Não acessa banco, não autentica usuários e não representa uma funcionalidade de negócio.

## Dependências locais

- JDK 21.
- O ZIP ZTF_J2EE disponibilizado pelo professor, extraído localmente. A fonte do framework não é copiada para este repositório público; o build recebe seu caminho por `ZTF_FRAMEWORK_HOME`.
- Tomcat 9, que implementa Servlet 4 (`javax.servlet`). Tomcat 10 usa outro namespace e não serve para este framework.
- `curl` e Python 3 para o teste HTTP.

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

O perfil PostgreSQL na configuração evita que o provisionador do framework abra o caminho de criação de MySQL. Este smoke test **não** abre conexão PostgreSQL nem comprova que o banco funciona.

## Estado

A única rota neste incremento é health/status. O Router do APO2 não herda endpoints SQL de demonstração. Autenticação, autorização multiempresa, persistência PostgreSQL, React e regras do TCC ainda não foram implementados.
