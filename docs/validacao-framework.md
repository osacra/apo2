# Validação inicial do framework ZTF_J2EE

**Data:** 2026-12-02 | **Status:** compilação, prova HTTP mínima e probe JDBC/PostgreSQL aprovados; migrações e funcionalidades do domínio ainda não implementadas.

## Ambiente e origem

- JDK `21.0.13.1` (`--release 21`).
- API `javax.servlet` 4.0.1; jar do Tomcat: `lib/servlet-api.jar`.
- Framework: ZIP `ProjetoExemplo.zip` recebido; compilado sem modificações a partir do diretório local do ZIP. Seu código-fonte e configuração demonstrativa não foram copiados para o repositório público.
- Runtime HTTP: Apache Tomcat 9.0.124. A documentação oficial do Tomcat 9 informa que ele implementa Servlet 4.0 e JSP 2.3 [1] [2]. O tarball foi baixado do servidor oficial e seu SHA-512 correspondeu ao checksum Apache [3].
- Banco do probe: PostgreSQL 16.15, cluster temporário local e banco de teste isolado; dados e cluster foram removidos ao final.
- Driver PostgreSQL: `postgresql-42.7.4.jar`, distribuído no ZIP recebido.

## Compilação e verificações não relacionadas a banco

As classes do framework compilaram sem alterações com JDK 21 e Servlet API 4.0.1; o primeiro build do exemplo gerou 34 classes. Foram aprovados **65 asserts em 7 grupos** da suíte fornecida, invocados isoladamente em uma cópia temporária: configuração; hashing/verificação de senhas; geradores e sanitização; conversão Base64; Router/ACL e hierarquia Servlet; logs simulados de e-mail/SMS; e URLs/views.

Os grupos 5 e 8 do `tests.RunAllTests` não foram executados. Eles auto-provisionam ou consultam MySQL e criam/atualizam/excluem usuário de teste. Nenhum dado de negócio foi gravado ou alterado.

## Prova HTTP do APO2

Foi criado um WAR temporário que compila o ZTF_J2EE diretamente do caminho local informado por `ZTF_FRAMEWORK_HOME` e acrescenta um único controller APO2. O pacote inclui as bibliotecas do ZIP, mas deliberadamente omite suas JSPs, configurações de demonstração e `routes.json` original.

O smoke test sobe uma instância Tomcat 9.0.124 isolada, chama `GET /apo2/api/health` e valida a resposta real: HTTP 200 com envelope JSON `{ "status": true, "code": 200, "data": { "service": "apo2-api", "status": "UP" } }`. Também confirma que `/apo2/api/consulta-direta`, endpoint de consulta SQL demonstrativo sem sessão no exemplo, retorna 404.

A prova HTTP usa o perfil `pgsql` para impedir o caminho de provisionamento MySQL do exemplo, mas o endpoint health não consulta dados. Essa prova não é evidência de JDBC.

## Probe JDBC/PostgreSQL

O script `backend/scripts/test-postgres.sh` recompila as classes do framework e executa `apo2.PostgresSmokeTest` com `DBConnection.getStaticConnection()`, perfil `pgsql` e driver `postgresql-42.7.4.jar`. A execução foi feita contra PostgreSQL 16.15 em cluster temporário ligado apenas a `127.0.0.1`, sem banco compartilhado.

Resultado: conexão JDBC aprovada; INSERT e SELECT com parâmetros aprovados; `ROLLBACK` validado; e `to_regclass` confirmou que a tabela temporária não persistiu após o rollback. O cluster e os arquivos temporários foram parados/removidos ao fim do teste.

**Limites:** foi validado apenas o método estático de conexão do framework. O construtor legado `new DBConnection()` continua MySQL-only. A conexão estática por perfil não constitui pool nem comprova segurança concorrente. O teste não aplicou migração versionada, não criou schema permanente, não validou CRUD do domínio nem a adequação do provisionador do framework ao PostgreSQL.

## O que permanece pendente

- Definir estratégia de vida útil/pool de conexões e mecanismo/convenção de migrações; executar migração versionada em PostgreSQL vazio.
- Integrar React/Axios à API Java.
- Implementar autenticação, autorização por papel e tenant, histórico e regras do TCC.
- Revisar e substituir o pepper de exemplo antes de habilitar autenticação; não há segredo de produção no repositório.

## Referências técnicas externas

[1]: https://tomcat.apache.org/download-90.cgi "Apache Tomcat 9 Downloads"
[2]: https://tomcat.apache.org/tomcat-9.0-doc/ "Apache Tomcat 9 Documentation"
[3]: https://downloads.apache.org/tomcat/tomcat-9/v9.0.124/bin/apache-tomcat-9.0.124.tar.gz.sha512 "Apache Tomcat 9.0.124 SHA-512 checksum"
