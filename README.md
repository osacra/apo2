# APO2 — Reconstrução do TCC

Reconstrução do sistema do repositório [`osacra/tcc`](https://github.com/osacra/tcc), migrando o backend Django/Python para Java e a interface para React, com PostgreSQL e uso do framework Java fornecido pelo professor (ZTF_J2EE).

## Estado atual

- **Fase:** validação do baseline técnico e preparação da primeira prova de integração.
- **Implementação do TCC:** ainda não iniciada; nenhum módulo de domínio foi migrado.
- **Fonte do TCC analisada:** `osacra/tcc`, branch `main`, commit `8991a9e32fcf5bac4a066054f0ef33013063820b`.
- **Framework de referência:** ZIP `ProjetoExemplo.zip` (ZTF_J2EE), contendo código, README e manual.
- **Build do framework:** as 34 classes Java compilaram com JDK 21.0.13.1 e Servlet API 4.0.1.
- **Testes sem banco:** 65 verificações passaram em 7 grupos, executados em cópia temporária.
- **Banco-alvo:** PostgreSQL. A suíte integral do exemplo não foi executada porque provisiona e modifica MySQL; PostgreSQL e runtime HTTP ainda não foram validados.

## Documentação

- [Análise inicial do TCC, regras, entidades, riscos e matriz de testes](docs/analise-inicial-tcc.md)
- [Validação de compilação e testes seguros do framework](docs/validacao-framework.md)

## Escopo funcional observado

O TCC atual cobre contas e organizações, papéis, transportadoras, motoristas, veículos, vínculos motorista–transportadora, solicitações de liberação, avaliação automática, decisão manual, revogação/expiração/utilização e histórico de eventos. A auditoria não encontrou entidade de ajudante no snapshot; confirmar o requisito antes de implementá-la.

## Próximos marcos

1. Demonstrar uma rota JSON mínima do framework em runtime HTTP compatível.
2. Validar acesso JDBC transacional em PostgreSQL isolado, sem usar o provisionador MySQL do exemplo.
3. Demonstrar a comunicação mínima React/Axios → API Java.
4. Implementar identidade, autorização e isolamento por organização antes dos cadastros e fluxos de negócio.

A compilação confirma somente que as classes do exemplo compilam no ambiente testado; não comprova implantação, suporte PostgreSQL ou equivalência funcional com o TCC.
