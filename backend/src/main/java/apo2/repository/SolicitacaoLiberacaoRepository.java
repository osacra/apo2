package apo2.repository;

import apo2.model.SolicitacaoLiberacao;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;

/** Acesso JDBC a solicitações de liberação com conexões independentes por operação. */
public final class SolicitacaoLiberacaoRepository {
    public SolicitacaoLiberacao criar(long motoristaId, String finalidade) throws SQLException {
        String motoristaSql = "SELECT id, nome FROM motoristas WHERE id = ? FOR KEY SHARE";
        String insertSql = "INSERT INTO solicitacoes_liberacao (motorista_id, finalidade) "
                + "VALUES (?, ?) RETURNING id, motorista_id, finalidade, status, criada_em";

        try (Connection connection = PostgresConnectionFactory.open()) {
            connection.setAutoCommit(false);
            try {
                String motoristaNome;
                try (PreparedStatement find = connection.prepareStatement(motoristaSql)) {
                    find.setLong(1, motoristaId);
                    try (ResultSet result = find.executeQuery()) {
                        if (!result.next()) {
                            connection.rollback();
                            return null;
                        }
                        motoristaNome = result.getString("nome");
                    }
                }

                SolicitacaoLiberacao solicitacao;
                try (PreparedStatement insert = connection.prepareStatement(insertSql)) {
                    insert.setLong(1, motoristaId);
                    insert.setString(2, finalidade);
                    try (ResultSet result = insert.executeQuery()) {
                        if (!result.next()) throw new SQLException("INSERT de solicitação não retornou a linha criada.");
                        solicitacao = map(result, motoristaNome);
                    }
                }
                connection.commit();
                return solicitacao;
            } catch (SQLException | RuntimeException e) {
                try {
                    connection.rollback();
                } catch (SQLException rollbackError) {
                    e.addSuppressed(rollbackError);
                }
                throw e;
            }
        }
    }

    public SolicitacaoLiberacao buscarPorId(long id) throws SQLException {
        String sql = "SELECT s.id, s.motorista_id, m.nome AS motorista_nome, s.finalidade, "
                + "s.status, s.criada_em FROM solicitacoes_liberacao s "
                + "JOIN motoristas m ON m.id = s.motorista_id WHERE s.id = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) {
                return result.next() ? map(result, result.getString("motorista_nome")) : null;
            }
        }
    }

    private static SolicitacaoLiberacao map(ResultSet result, String motoristaNome) throws SQLException {
        Timestamp timestamp = result.getTimestamp("criada_em");
        String criadaEm = timestamp == null ? null : timestamp.toInstant().toString();
        return new SolicitacaoLiberacao(
                result.getLong("id"),
                result.getLong("motorista_id"),
                motoristaNome,
                result.getString("finalidade"),
                result.getString("status"),
                criadaEm);
    }
}
