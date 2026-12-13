# APO2 — aplicação acadêmica

O APO2 é um recorte demonstrável sobre cadastro de motoristas e solicitações de liberação. O projeto usa Java 21, o framework ZTF_J2EE recebido do professor, Tomcat 9, PostgreSQL, JSP, Bootstrap 5 e jQuery AJAX. Ele não reconstrói nem pretende equivaler funcionalmente ao TCC Django em [`osacra/tcc`](https://github.com/osacra/tcc); esse repositório permanece apenas como referência e não foi alterado.

## Funcionalidades e perfis

- **Administrador:** consulta, cria, atualiza e exclui motoristas; associa anexos a motoristas; consulta todas as solicitações.
- **Usuário:** consulta motoristas e solicitações próprias; registra solicitações; consulta e baixa anexos.
- **Ambos os perfis:** usam sessão HTTP; os pedidos criados ficam associados ao usuário autenticado no servidor.
- **Anexos:** PDF, JPEG ou PNG, até 10 MiB; os bytes ficam fora da área pública do WAR e o banco guarda metadados, hash SHA-256 e chave aleatória UUID.

A solicitação é registrada como `SOLICITADA`. O recorte não avalia nem aprova pedidos. Não implementa organizações/tenant, veículos, transportadoras, regras R01–R05 ou o ciclo completo de liberação do TCC.

## Arquitetura e tecnologias

O backend separa controllers, services, repositories e modelos. As consultas PostgreSQL usam JDBC, `PreparedStatement` e `try-with-resources`. O banco é inicializado pelo SQL em `database/banco.sql` ou pelas migrations V1/V2 em `backend/db/migrations/`.

A interface implantada é JSP em `backend/src/main/webapp/WEB-INF/views/`, com Bootstrap 5, jQuery, JSON e AJAX. `FormData` transporta anexos. As fontes React/Vite em `frontend/` são mantidas como referência acadêmica; o build Vite é validado, mas a saída React não é servida como interface concorrente no WAR.

O WAR usa `javax.servlet`; por isso, o runtime esperado é Tomcat 9, não Tomcat 10. O build compila as classes de base do ZTF a partir do caminho local informado em `ZTF_FRAMEWORK_HOME` e inclui no WAR somente Gson e o driver PostgreSQL usados pelo APO2.

## Requisitos

- JDK 21.
- Apache Tomcat 9.
- PostgreSQL 16 ou versão compatível com as migrations.
- Node.js/npm para o build da referência React e execução do Vitest.
- O ZIP do ZTF_J2EE fornecido pelo professor, extraído localmente. Defina `ZTF_FRAMEWORK_HOME` para a raiz extraída `ProjetoExemplo`.
- `psql`, `curl`, Python 3 e `jar` para os smokes. Chromium é opcional, mas habilita testes de navegador das telas JSP.

O ZIP recebido não traz arquivo de licença ou autorização geral de redistribuição. Por isso, o projeto não versiona o framework nem inclui o WAR gerado. Consulte a seção [dependência externa e empacotamento](#dependência-externa-e-empacotamento) antes de redistribuir classes do ZTF.

## Preparar PostgreSQL

Crie um usuário e uma base de dados locais. Defina uma senha fora do repositório:

```sql
CREATE ROLE apo2 LOGIN PASSWORD 'defina-uma-senha-local';
CREATE DATABASE apo2 OWNER apo2;
```

Configure a conexão para o processo do Tomcat:

```sh
export PGHOST=127.0.0.1
export PGPORT=5432
export PGDATABASE=apo2
export PGUSER=apo2
export PGPASSWORD='senha-configurada-localmente'
```

Em uma base vazia, carregue a estrutura reproduzível e os dados demonstrativos:

```sh
psql -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -d "$PGDATABASE" \
  -v ON_ERROR_STOP=1 -f database/banco.sql
```

Como alternativa para acompanhar a evolução incremental do schema, use `backend/scripts/migrate-postgres.sh` com as mesmas variáveis de conexão. O script aplica V1 e V2 e consulta `apo2_schema_migrations` para não repetir versões registradas. Use `database/banco.sql` em base nova; não misture os dois métodos sobre uma base parcialmente inicializada.

O SQL completo cria constraints e índices, duas contas demonstrativas, cinco motoristas e cinco solicitações. As credenciais são:

| Perfil | E-mail | Senha de demonstração |
|---|---|---|
| Admin | `admin@apo2.local` | `Adm1n@APO2-2026` |
| Usuário | `usuario@apo2.local` | `User@APO2-2026!` |

Os hashes armazenados são PBKDF2-HMAC-SHA256 com salt individual e 210.000 iterações. As credenciais são públicas e destinam-se apenas a demonstração local. Não use essas contas nem dados reais em produção.

## Compilar e executar no Tomcat

Defina o caminho local do framework e do Tomcat, e gere o WAR:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
backend/scripts/build-war.sh
```

O artefato é `backend/build/apo2.war`. Para uma execução local manual:

```sh
cp backend/build/apo2.war "$TOMCAT_HOME/webapps/apo2.war"
export CATALINA_HOME="$TOMCAT_HOME"
mkdir -p "$HOME/apo2-uploads"
export APO2_UPLOAD_DIR="$HOME/apo2-uploads"
"$TOMCAT_HOME/bin/catalina.sh" run
```

Passe ao processo do Tomcat as variáveis `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` e `PGPASSWORD`. O diretório `APO2_UPLOAD_DIR` deve permitir escrita pelo usuário do Tomcat e permanecer fora do webapp. Sem essa variável, o serviço usa `$CATALINA_BASE/apo2-uploads` (ou uma pasta temporária quando `catalina.base` não estiver disponível).

A aplicação fica no contexto `/apo2`: `/apo2/login`, `/apo2/admin` e `/apo2/usuario`.

## API e autorização

As respostas JSON seguem o envelope `status`, `message` e `data`. O status é `success` ou `error`. Downloads protegidos retornam bytes do arquivo, não o envelope JSON.

| Método e rota | Acesso | Resultado principal |
|---|---|---|
| `GET /api/health` | Público | Saúde técnica. |
| `POST /api/auth/login` | Público | Login com e-mail e senha; cria sessão e redirecionamento por perfil. |
| `GET /api/auth/me` | Sessão | Identidade da sessão atual. |
| `POST /api/auth/logout` | Sessão | Invalida a sessão. |
| `GET /api/motoristas` | Admin e Usuário | Lista de motoristas. |
| `POST /api/motoristas` | Admin | Cria motorista. |
| `PUT /api/motoristas/{id}` | Admin | Atualiza motorista. |
| `DELETE /api/motoristas/{id}` | Admin | Exclui motorista sem dependências; conflito retorna `409`. |
| `GET /api/solicitacoes-liberacao` | Admin e Usuário | Admin vê todas; Usuário vê apenas as próprias. |
| `POST /api/solicitacoes-liberacao` | Admin e Usuário | Registra solicitação como `SOLICITADA`. |
| `GET /api/solicitacoes-liberacao/{id}` | Admin e Usuário | Admin consulta qualquer pedido; Usuário só o próprio. Pedido alheio retorna `404`. |
| `GET /api/arquivos?motoristaId={id}` | Admin e Usuário | Lista metadados e links de download do motorista. |
| `POST /api/arquivos` | Admin | Envia PDF/JPEG/PNG até 10 MiB usando multipart. |
| `GET /api/arquivos/{id}` | Admin e Usuário | Baixa o anexo por endpoint autenticado. |

Dados inválidos retornam `400`; sessão ausente ou inválida retorna `401`; perfil sem permissão retorna `403`; recurso inexistente retorna `404`; CPF duplicado ou exclusão bloqueada retorna `409`; arquivo acima do limite retorna `413`.

## Sessões e limites de segurança

As senhas usam PBKDF2-HMAC-SHA256, salt aleatório individual, chave de 256 bits e 210.000 iterações. No login, a sessão anterior é invalidada, o `JSESSIONID` é rotacionado e o timeout por inatividade é de 30 minutos. O logout invalida a sessão.

O perfil e o estado ativo são lidos no login e copiados para a sessão. Mudanças feitas no banco depois do login não revogam imediatamente uma sessão existente; passam a valer em novo login, logout ou expiração por inatividade. O smoke atual verifica bloqueio de contas inativas no login, rotação do identificador e logout.

A autorização de leitura de anexos exige login, mas não verifica propriedade por usuário ou solicitação: qualquer usuário autenticado pode listar e baixar anexos de qualquer motorista. O upload continua exclusivo do Admin. Não há API de substituição ou exclusão de anexos neste recorte. A política de acesso a documentos deve ser revista antes de usar dados sensíveis.

Este projeto é acadêmico, não produção. Não inclui MFA, limitação de tentativas de login ou fluxo explícito de token CSRF. CPF é validado por formato de 11 dígitos, não por dígitos verificadores. Use somente dados sintéticos em ambiente local.

## Testes executados

A validação integrada usa uma base `*_test`, PostgreSQL temporário e Tomcat 9 temporário:

```sh
export ZTF_FRAMEWORK_HOME="/caminho/para/ProjetoExemplo"
export TOMCAT_HOME="/caminho/para/apache-tomcat-9"
export PGHOST=127.0.0.1 PGPORT=5432 PGDATABASE=apo2_test PGUSER=postgres
export APO2_ALLOW_DB_TESTS=yes
backend/scripts/smoke-domain.sh
```

O script protege o banco pelo nome `_test`, aplica as migrations duas vezes, compila o WAR, confirma que ele contém só Gson e PostgreSQL, executa testes Java e levanta Tomcat em uma porta livre. Em seguida, verifica JSON/status HTTP, sessão e ACL, CRUD, isolamento, JSP/assets, AJAX, upload/download e limite de 10 MiB. Se Chromium estiver instalado, carrega `admin.js` e `usuario.js` reais para exercitar CRUD, `FormData`, download e solicitação. Os dados criados pelo smoke são removidos.

Os sete testes Vitest da referência React são executados separadamente:

```sh
cd frontend
npm ci
npm test
```

As telas JSP são exercitadas no navegador pelo `smoke-domain.sh`; os testes Vitest não representam a interface implantada. O WAR observado nessa validação compilou 50 classes Java e continha `gson-2.10.1.jar` e `postgresql-42.7.4.jar`.

## Documentação do projeto

- [Escopo, arquitetura e matriz de evidências](docs/escopo-academico.md)
- [Casos de uso textuais](docs/casos-de-uso.md)
- [Diagrama UML de casos de uso](docs/uml/casos-de-uso.puml) e [imagem PNG](docs/uml/casos-de-uso.png)
- [Diagrama UML de classes](docs/uml/classes.puml) e [imagem PNG](docs/uml/classes.png)
- [Roteiro sugerido para vídeo de 6–10 minutos](docs/roteiro-video.md)
- [Validação técnica do framework](docs/validacao-framework.md)
- [Instruções específicas do backend](backend/README.md)
- [Análise histórica do TCC](docs/analise-inicial-tcc.md)

## Dependência externa e empacotamento

O build exige o ZTF_J2EE recebido separadamente e apontado por `ZTF_FRAMEWORK_HOME`. A cópia local do framework não inclui arquivo de licença ou autorização geral de redistribuição. A orientação geral do [GitHub sobre licenças de repositórios](https://docs.github.com/articles/licensing-a-repository) não resolve a permissão acadêmica específica. O pacote-fonte exclui o código do framework, JARs, classes compiladas e o WAR, que contém classes do ZTF. Solicite autorização escrita ao professor/titular antes de incluir esses elementos em uma entrega redistribuível.

Gere o ZIP a partir do snapshot commitado, com o repositório limpo:

```sh
scripts/package-source.sh
# Opcional: informe um destino absoluto fora do repositório.
scripts/package-source.sh /caminho/fora-do-repositorio/apo2-source.zip
```

Sem argumento, o script grava `../apo2-source.zip`. Ele inclui arquivos rastreados do projeto, recursos, SQL, documentação e manifestos de dependências. Exclui `.git`, `node_modules`, pastas de build, arquivos com nomes comuns de ambiente/segredos, binários JAR/WAR e caminhos do ZTF. O script valida o ZIP e informa o commit de origem e o SHA-256. Para compilar, obtenha o ZTF_J2EE separadamente e defina `ZTF_FRAMEWORK_HOME`.

## Integrantes e vídeo

Preencha os dados confirmados pela equipe e duplique a linha abaixo conforme necessário. Os nomes, prontuários e tarefas não foram informados neste repositório.

| Integrante | Prontuário | Tarefas realizadas |
|---|---|---|
| `[PREENCHER]` | `[PREENCHER]` | `[PREENCHER]` |

**Link do vídeo de apresentação:** `[PREENCHER APÓS A GRAVAÇÃO]`
