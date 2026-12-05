# APO2 — Reconstrução do TCC

Reconstrução do sistema do repositório [`osacra/tcc`](https://github.com/osacra/tcc), migrando o backend Django/Python para Java e a interface para React, com PostgreSQL e uso do framework Java fornecido pelo professor (ZTF_J2EE).

## Estado atual

- **Marcos técnicos:** baseline do framework, endpoint HTTP, prova mínima de JDBC/PostgreSQL e primeiro frontend React/Vite empacotado no WAR concluídos; migrações e módulos de negócio ainda não foram implementados.
- **Implementação do TCC:** os módulos de domínio ainda não foram migrados.
- **Endpoint disponível:** `GET /api/health`, implementado sobre `controllers.Controller`, `JsonResponse` e o Router declarativo do ZTF_J2EE.
- **Frontend técnico:** React com Vite e Axios consulta `api/health`; a tela apenas informa saúde, não autentica usuários nem executa operações de negócio.
- **Validação:** 65 verificações do framework não relacionadas a banco, 2 testes Vitest, build Vite, smoke HTTP no Tomcat 9.0.124 e probe JDBC no PostgreSQL 16.15 aprovados. O smoke confirma a raiz e os assets estáticos em HTTP 200; a execução do bundle em navegador real ainda não foi testada.
- **Segurança desta etapa:** o WAR inclui somente o controller APO2 de health e a classe-base compartilhada do ZTF_J2EE; controllers servlet de demonstração são excluídos. A rota SQL demonstrativa responde 404.
- **Fonte do TCC analisada:** `osacra/tcc`, branch `main`, commit `8991a9e32fcf5bac4a066054f0ef33013063820b`.
- **PostgreSQL:** o driver JDBC 42.7.4 e `DBConnection.getStaticConnection()` conectaram a um cluster isolado. O teste usou prepared statements e transação com tabela temporária revertida; não aplicou migração nem deixou schema persistente. O pool/conexão por requisição ainda não foi validado.

## Documentação

- [Análise inicial do TCC, regras, entidades, riscos e matriz de testes](docs/analise-inicial-tcc.md)
- [Recorte acadêmico mínimo, etapas e matriz de aceite](docs/escopo-academico.md)
- [Validação compilada, HTTP e JDBC/PostgreSQL](docs/validacao-framework.md)
- [Como compilar e testar o backend Java](backend/README.md)

## Escopo funcional observado

O TCC atual cobre contas e organizações, papéis, transportadoras, motoristas, veículos, vínculos motorista–transportadora, solicitações de liberação, avaliação automática, decisão manual, revogação/expiração/utilização e histórico de eventos. A auditoria não encontrou entidade de ajudante no snapshot; confirmar o requisito antes de implementá-la.

## Próximos marcos

1. Definir estratégia de pool/vida útil de conexão e ferramenta ou convenção de migrações; executar uma migração versionada em PostgreSQL limpo.
2. Validar em navegador real o bundle React e a chamada Axios até a API Java; expandir o frontend além da tela diagnóstica quando os contratos de domínio estiverem definidos.
3. Implementar identidade, autorização e isolamento por organização antes dos cadastros e fluxos de negócio.

A rota de saúde e o probe JDBC comprovam partes isoladas do runtime. Não comprovam persistência durável do domínio, autenticação, isolamento multiempresa ou equivalência funcional com o TCC.
