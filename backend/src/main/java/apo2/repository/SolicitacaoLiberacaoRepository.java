package apo2.repository;

import apo2.model.SolicitacaoLiberacao;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.List;

/** Acesso JDBC a solicitações com escopo de proprietário aplicado na consulta SQL. */
public final class SolicitacaoLiberacaoRepository {
    public SolicitacaoLiberacao criar(long motoristaId, long usuarioId, String finalidade) throws SQLException {
        String sql = "WITH alvo AS (SELECT id, nome FROM motoristas WHERE id = ? FOR KEY SHARE), "
                + "criada AS (INSERT INTO solicitacoes_liberacao (motorista_id, usuario_id, finalidade) "
                + "SELECT alvo.id, ?, ? FROM alvo "
                + "RETURNING id, motorista_id, usuario_id, finalidade, status, criada_em) "
                + "SELECT criada.*, alvo.nome AS motorista_nome FROM criada JOIN alvo ON alvo.id = criada.motorista_id";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, motoristaId);
            statement.setLong(2, usuarioId);
            statement.setString(3, finalidade);
            try (ResultSet result = statement.executeQuery()) { return result.next() ? map(result) : null; }
        }
    }

    public List<SolicitacaoLiberacao> listarPorUsuario(long usuarioId) throws SQLException {
        String sql = selectColumns() + " WHERE s.usuario_id = ? ORDER BY s.criada_em DESC, s.id DESC";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, usuarioId);
            try (ResultSet result = statement.executeQuery()) { return mapAll(result); }
        }
    }

    public List<SolicitacaoLiberacao> listarTodas() throws SQLException {
        String sql = selectColumns() + " ORDER BY s.criada_em DESC, s.id DESC";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql);
             ResultSet result = statement.executeQuery()) { return mapAll(result); }
    }

    public SolicitacaoLiberacao buscarPorId(long id, long usuarioId) throws SQLException {
        String sql = selectColumns() + " WHERE s.id = ? AND s.usuario_id = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            statement.setLong(2, usuarioId);
            try (ResultSet result = statement.executeQuery()) { return result.next() ? map(result) : null; }
        }
    }

    public SolicitacaoLiberacao buscarPorIdAdmin(long id) throws SQLException {
        String sql = selectColumns() + " WHERE s.id = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) { return result.next() ? map(result) : null; }
        }
    }

    private static String selectColumns() {
        return "SELECT s.id, s.motorista_id, s.usuario_id, m.nome AS motorista_nome, s.finalidade, "
                + "s.status, s.criada_em FROM solicitacoes_liberacao s "
                + "JOIN motoristas m ON m.id = s.motorista_id";
    }

    private static List<SolicitacaoLiberacao> mapAll(ResultSet result) throws SQLException {
        List<SolicitacaoLiberacao> values = new ArrayList<>();
        while (result.next()) values.add(map(result));
        return values;
    }

    private static SolicitacaoLiberacao map(ResultSet result) throws SQLException {
        Timestamp timestamp = result.getTimestamp("criada_em");
        String criadaEm = timestamp == null ? null : timestamp.toInstant().toString();
        return new SolicitacaoLiberacao(result.getLong("id"), result.getLong("motorista_id"),
                result.getLong("usuario_id"), result.getString("motorista_nome"), result.getString("finalidade"),
                result.getString("status"), criadaEm);
    }
}
