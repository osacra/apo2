package apo2.repository;

import apo2.model.Motorista;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/** Acesso JDBC a motoristas; cada método abre e fecha sua própria conexão. */
public final class MotoristaRepository {
    public List<Motorista> listar() throws SQLException {
        String sql = "SELECT id, nome, cpf FROM motoristas ORDER BY nome, id";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql);
             ResultSet results = statement.executeQuery()) {
            List<Motorista> motoristas = new ArrayList<>();
            while (results.next()) motoristas.add(map(results));
            return motoristas;
        }
    }

    public Motorista buscarPorId(long id) throws SQLException {
        String sql = "SELECT id, nome, cpf FROM motoristas WHERE id = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            try (ResultSet result = statement.executeQuery()) { return result.next() ? map(result) : null; }
        }
    }

    public Motorista criar(String nome, String cpf) throws SQLException {
        String sql = "INSERT INTO motoristas (nome, cpf) VALUES (?, ?) RETURNING id, nome, cpf";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, nome);
            statement.setString(2, cpf);
            try (ResultSet result = statement.executeQuery()) {
                if (!result.next()) throw new SQLException("INSERT de motorista não retornou a linha criada.");
                return map(result);
            }
        }
    }

    public Motorista atualizar(long id, String nome, String cpf) throws SQLException {
        String sql = "UPDATE motoristas SET nome = ?, cpf = ? WHERE id = ? RETURNING id, nome, cpf";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, nome);
            statement.setString(2, cpf);
            statement.setLong(3, id);
            try (ResultSet result = statement.executeQuery()) { return result.next() ? map(result) : null; }
        }
    }

    public boolean excluir(long id) throws SQLException {
        String sql = "DELETE FROM motoristas WHERE id = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setLong(1, id);
            return statement.executeUpdate() == 1;
        }
    }

    private static Motorista map(ResultSet result) throws SQLException {
        return new Motorista(result.getLong("id"), result.getString("nome"), result.getString("cpf"));
    }
}
