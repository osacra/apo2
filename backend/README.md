# Backend APO2

O backend Java 21 usa o Router/Controller do ZTF_J2EE, executa em Tomcat 9 (`javax.servlet`) e persiste em PostgreSQL por JDBC. A interface final servida pelo WAR é JSP, Bootstrap 5 e jQuery AJAX; as fontes React/Vite continuam como referência, não como tela implantada.

Consulte o [README principal](../README.md) para matriz de rotas e perfis, credenciais de demonstração, casos de uso e limitações de segurança.

## Dependências

- JDK 21 e Apache Tomcat 9.
- PostgreSQL 16 ou compatível com as migrations.
- Node.js/npm para compilar a referência React e executar Vitest.
- Cópia local do ZIP ZTF_J2EE fornecido pelo professor, extraída como `ProjetoExemplo`; não está neste repositório.
- `psql`, `curl`, `jar`, Python 3 e Chromium opcional para os testes completos.

A raiz do framework deve conter `src/main/java` e `src/main/webapp/WEB-INF/lib`. O build compila as classes necessárias do ZTF, mas não inclui o framework inteiro. O WAR recebe somente Gson e o driver PostgreSQL. A pasta `mail/Mail.java` e drivers de MySQL, Oracle, DB2 e SQLite não são necessários ao APO2 e não são empacotados.

## Compilar WAR

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
backend/scripts/build-war.sh
```

O resultado é `backend/build/apo2.war`, ignorado pelo Git. O script instala as dependências npm travadas pelo `frontend/package-lock.json`, valida o build de referência React e compila o backend contra a Servlet API do Tomcat 9. As JSPs, assets Bootstrap/jQuery, rotas e configuração de exemplo do APO2 são copiados ao WAR; views e rotas demonstrativas do ZTF não são copiadas.

O WAR contém classes compiladas do framework. Por ausência de termos explícitos de redistribuição junto ao ZIP recebido, não redistribua o WAR até obter autorização do professor/titular.

## PostgreSQL e configuração

Crie uma base vazia e escolha uma das opções:

1. **SQL completo:** execute `psql -v ON_ERROR_STOP=1 -f database/banco.sql` na raiz do repositório. Cria schema, constraints, seeds Admin/Usuário, cinco motoristas e cinco solicitações.
2. **Migrations:** exporte `PGHOST`, `PGPORT`, `PGDATABASE` e `PGUSER`, depois execute `backend/scripts/migrate-postgres.sh`. V1 e V2 são registradas em `apo2_schema_migrations` e uma versão aplicada não é repetida.

Para conexões do backend, exporte também `PGPASSWORD` no ambiente do processo Tomcat. Não coloque credenciais em arquivos versionados. `backend/src/main/webapp/WEB-INF/etc/config.example.json` é uma configuração sem segredo; a conexão dos repositories APO2 usa `PGHOST`, `PGPORT` (padrão 5432), `PGDATABASE`, `PGUSER` e `PGPASSWORD`.

Configure `APO2_UPLOAD_DIR` para um diretório gravável pelo Tomcat e fora da pasta implantada. Se não for definida, os anexos são gravados em `$CATALINA_BASE/apo2-uploads` ou na pasta temporária da JVM.

## Implantar localmente

```sh
cp backend/build/apo2.war "$TOMCAT_HOME/webapps/apo2.war"
export CATALINA_HOME="$TOMCAT_HOME"
export PGHOST=127.0.0.1 PGPORT=5432 PGDATABASE=apo2 PGUSER=apo2
export PGPASSWORD='senha-local'
export APO2_UPLOAD_DIR="$HOME/apo2-uploads"
mkdir -p "$APO2_UPLOAD_DIR"
"$TOMCAT_HOME/bin/catalina.sh" run
```

A aplicação fica em `/apo2`; as páginas são `/apo2/login`, `/apo2/admin` e `/apo2/usuario`. Em produção, os exemplos acima não substituem gestão segura de segredos, TLS, proteção CSRF e políticas de acesso a documentos.

## Testes

O teste integrado exige banco isolado terminado em `_test` e opt-in explícito:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
export PGHOST=127.0.0.1 PGPORT=5432 PGDATABASE=apo2_test PGUSER=postgres
export APO2_ALLOW_DB_TESTS=yes
backend/scripts/smoke-domain.sh
```

O script aplica V1/V2 duas vezes, confere o WAR e suas dependências, executa os testes Java, inicia Tomcat em diretório/porta temporários, invoca `smoke-auth.sh` e valida a API. Com Chromium, também executa os scripts reais das telas Admin e Usuário. Os dados sintéticos são removidos no encerramento.

Os sete testes Vitest são da referência React, não substituem os testes das JSPs:

```sh
cd frontend && npm ci && npm test
```
