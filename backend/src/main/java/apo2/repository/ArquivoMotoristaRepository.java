package apo2.repository;

import apo2.model.ArquivoMotorista;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** Acesso aos metadados de arquivo; nenhum caminho de sistema é persistido. */
public final class ArquivoMotoristaRepository {
    public ArquivoMotorista criar(long motoristaId, long enviadoPor, UUID storageKey, String nome,
            String mimeType, long tamanho, String sha256) throws SQLException {
        String sql = "INSERT INTO arquivos_motorista (motorista_id, enviado_por, storage_key, nome_original, "
                + "mime_type, tamanho_bytes, sha256) VALUES (?, ?, ?, ?, ?, ?, ?) "
                + "RETURNING id, motorista_id, storage_key, nome_original, mime_type, tamanho_bytes, sha256, criado_em";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, motoristaId);
            statement.setLong(2, enviadoPor);
            statement.setObject(3, storageKey);
            statement.setString(4, nome);
            statement.setString(5, mimeType);
            statement.setLong(6, tamanho);
            statement.setString(7, sha256);
            try (ResultSet result = statement.executeQuery()) {
                if (!result.next()) throw new SQLException("INSERT de arquivo não retornou a linha criada.");
                return map(result);
            }
        }
    }

    public List<ArquivoMotorista> listarPorMotorista(long motoristaId) throws SQLException {
        String sql = "SELECT id, motorista_id, storage_key, nome_original, mime_type, tamanho_bytes, sha256, criado_em "
                + "FROM arquivos_motorista WHERE motorista_id = ? ORDER BY criado_em DESC, id DESC";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, motoristaId);
            try (ResultSet result = statement.executeQuery()) {
                List<ArquivoMotorista> files = new ArrayList<>();
                while (result.next()) files.add(map(result));
                return files;
            }
        }
    }

    public ArquivoMotorista buscarPorId(long id) throws SQLException {
        String sql = "SELECT id, motorista_id, storage_key, nome_original, mime_type, tamanho_bytes, sha256, criado_em "
                + "FROM arquivos_motorista WHERE id = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) { return result.next() ? map(result) : null; }
        }
    }

    private static ArquivoMotorista map(ResultSet result) throws SQLException {
        Timestamp timestamp = result.getTimestamp("criado_em");
        String criadoEm = timestamp == null ? null : timestamp.toInstant().toString();
        return new ArquivoMotorista(result.getLong("id"), result.getLong("motorista_id"),
                UUID.fromString(result.getString("storage_key")), result.getString("nome_original"),
                result.getString("mime_type"), result.getLong("tamanho_bytes"), result.getString("sha256"), criadoEm);
    }
}
