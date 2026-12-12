# Validação técnica do APO2 e do ZTF_J2EE

**Atualização:** 2026-12-12. Este documento consolida a prova técnica inicial do framework e as validações executadas no APO2. O escopo funcional vigente está em [`escopo-academico.md`](escopo-academico.md).

## Ambiente verificado

- JDK 21.
- Apache Tomcat 9.0.125 e API `javax.servlet` do Tomcat.
- PostgreSQL 16.15 em cluster temporário local.
- Chromium headless para os testes das telas JSP.
- ZTF_J2EE extraído localmente de `ProjetoExemplo.zip` e apontado por `ZTF_FRAMEWORK_HOME`.

O código-fonte do framework não foi alterado. O build compila as classes de base necessárias e as classes APO2. A versão validada produziu um WAR com 50 classes; o inventário do artefato mostrou somente `gson-2.10.1.jar` e `postgresql-42.7.4.jar`. Drivers MySQL, Oracle, DB2 e SQLite, além das dependências de e-mail do exemplo, não são empacotados pelo APO2.

## Validações atuais

`backend/scripts/smoke-domain.sh` aplica migrations V1/V2, reaplica-as para testar idempotência, gera WAR, compila/executa os testes Java e inicia Tomcat em diretório e porta temporários. A validação mais recente confirmou:

- conexão JDBC PostgreSQL, parâmetros, rollback, CRUD, constraints, ownership e isolamento de solicitações;
- sessão HTTP, login inválido, conta inativa, `JSESSIONID` rotacionado, invalidação da sessão anterior e logout;
- HTTP `200`, `201`, `400`, `401`, `403`, `404`, `409` e `413`, conforme o cenário;
- JSPs e assets Bootstrap/jQuery locais, proteção de `WEB-INF`, contrato JSON e execução de AJAX;
- interface Admin real com Chromium: criação, edição, exclusão, upload `FormData` e download protegido;
- interface Usuário real com Chromium: criação e consulta de solicitação;
- upload PDF válido, tipo inválido, download por sessão, ausência de URL estática pública e rejeição de arquivo acima de 10 MiB;
- migrations idempotentes e build limitado aos JARs necessários.

A suíte Vitest da referência React passou com 7 testes. Ela não substitui o teste Chromium das JSPs. O WAR e os clusters de validação são artefatos locais/temporários e não são incluídos no repositório ou no ZIP fonte.

## Compatibilidade e fronteiras

O framework recebido usa `javax.servlet`, por isso o projeto depende de Tomcat 9. Tomcat 10 migra para o namespace Jakarta e não é substituto direto. O APO2 não usa a conexão estática compartilhada do framework para as operações de domínio; cada repository abre sua própria conexão PostgreSQL e fecha recursos com `try-with-resources`.

A configuração de exemplo aponta para perfil `pgsql`; as operações próprias do APO2 recebem parâmetros de conexão por `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` e `PGPASSWORD`. O provisionador demonstrativo do ZTF não cria o schema do APO2. A estrutura vem de `database/banco.sql` ou das migrations próprias.

## Redistribuição do framework

O `ProjetoExemplo.zip` local não contém arquivo de licença ou termos de redistribuição identificáveis. O perfil indicado pelo material de exemplo é [cleber-oliveira no GitHub][2]. O projeto público [ZaitTinyFramework-2.0][3] é descrito como PHP e não identifica o ZTF_J2EE Java recebido.

O GitHub explica que a licença de um repositório define permissões de uso e redistribuição [1]. Essa orientação geral não determina eventual acordo acadêmico privado. Por isso, o ZIP fonte do APO2 não inclui framework/JARs e o WAR gerado não é distribuído. É necessária autorização expressa do professor/titular antes de redistribuir as classes do framework ou um binário que as contenha.

## Referências técnicas

- [Apache Tomcat 9 Downloads](https://tomcat.apache.org/download-90.cgi)
- [Documentação Apache Tomcat 9](https://tomcat.apache.org/tomcat-9.0-doc/)

## References

[1]: https://docs.github.com/articles/licensing-a-repository "Licensing a repository | GitHub Docs"
[2]: https://github.com/cleber-oliveira "GitHub profile: cleber-oliveira"
[3]: https://github.com/cleber-oliveira/ZaitTinyFramework-2.0 "ZaitTinyFramework 2.0"
