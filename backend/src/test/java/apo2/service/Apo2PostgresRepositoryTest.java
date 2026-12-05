package apo2.service;

import apo2.model.Motorista;
import apo2.model.SolicitacaoLiberacao;
import apo2.repository.MotoristaRepository;
import apo2.repository.PostgresConnectionFactory;
import apo2.repository.SolicitacaoLiberacaoRepository;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;

/** Integração standalone. Requer opt-in e nome de base terminado em _test. */
public final class Apo2PostgresRepositoryTest {
    private Apo2PostgresRepositoryTest() {}

    public static void main(String[] args) throws Exception {
        String database = System.getenv("PGDATABASE");
        if (!"yes".equals(System.getenv("APO2_ALLOW_DB_TESTS"))
                || database == null || !database.endsWith("_test")) {
            throw new IllegalStateException("Teste bloqueado: defina APO2_ALLOW_DB_TESTS=yes e use PGDATABASE terminado em _test.");
        }

        MotoristaService motoristas = new MotoristaService();
        SolicitacaoLiberacaoService solicitacoes = new SolicitacaoLiberacaoService();
        String cpf = String.format("%011d", Math.floorMod(System.nanoTime(), 100_000_000_000L));
        Motorista motorista = null;
        try {
            motorista = motoristas.criar("Teste APO2 integração", cpf);
            if (!cpf.equals(motorista.getCpf())) throw new AssertionError("CPF não foi persistido normalizado");

            try {
                motoristas.criar("Outro teste", cpf);
                throw new AssertionError("CPF duplicado deveria ser rejeitado");
            } catch (DuplicateCpfException expected) {
                // Restrição UNIQUE foi respeitada.
            }

            SolicitacaoLiberacao created = solicitacoes.criar(motorista.getId(), "Teste persistência");
            if (created.getId() <= 0 || created.getMotoristaId() != motorista.getId()
                    || !"Teste APO2 integração".equals(created.getMotoristaNome())
                    || !"SOLICITADA".equals(created.getStatus()) || created.getCriadaEm() == null) {
                throw new AssertionError("Solicitação criada com dados inesperados");
            }
            SolicitacaoLiberacao loaded = solicitacoes.buscar(created.getId());
            if (!created.getCriadaEm().equals(loaded.getCriadaEm())
                    || !created.getFinalidade().equals(loaded.getFinalidade())
                    || loaded.getMotoristaId() != motorista.getId()) {
                throw new AssertionError("Solicitação lida difere da linha persistida");
            }

            try {
                solicitacoes.criar(Long.MAX_VALUE, "Motorista inexistente");
                throw new AssertionError("Motorista inexistente deveria ser rejeitado");
            } catch (ResourceNotFoundException expected) {
                // O service evita criar solicitação sem motorista.
            }
            try (Connection connection = PostgresConnectionFactory.open();
                 PreparedStatement invalidForeignKey = connection.prepareStatement(
                         "INSERT INTO solicitacoes_liberacao (motorista_id, finalidade) VALUES (?, ?)")) {
                invalidForeignKey.setLong(1, Long.MAX_VALUE);
                invalidForeignKey.setString(2, "Tentativa de vínculo inválido");
                try {
                    invalidForeignKey.executeUpdate();
                    throw new AssertionError("A constraint FK deveria rejeitar motorista inexistente");
                } catch (SQLException expected) {
                    if (!"23503".equals(expected.getSQLState())) throw expected;
                }
            }
            try {
                solicitacoes.buscar(Long.MAX_VALUE);
                throw new AssertionError("ID inexistente deveria ser rejeitado");
            } catch (ResourceNotFoundException expected) {
                // ID não persistido.
            }
            System.out.println("apo2_postgres_repository=passed");
        } finally {
            if (motorista != null) {
                try (Connection connection = PostgresConnectionFactory.open()) {
                    try (PreparedStatement deleteSolicitacoes = connection.prepareStatement(
                            "DELETE FROM solicitacoes_liberacao WHERE motorista_id = ?")) {
                        deleteSolicitacoes.setLong(1, motorista.getId());
                        deleteSolicitacoes.executeUpdate();
                    }
                    try (PreparedStatement deleteMotorista = connection.prepareStatement(
                            "DELETE FROM motoristas WHERE id = ?")) {
                        deleteMotorista.setLong(1, motorista.getId());
                        deleteMotorista.executeUpdate();
                    }
                }
            }
        }
    }
}
