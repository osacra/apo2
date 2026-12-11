package apo2.repository;

import apo2.model.Usuario;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Locale;

/** Consultas JDBC de autenticação no PostgreSQL do APO2. */
public final class UsuarioRepository {
    public Usuario buscarPorEmail(String email) throws SQLException {
        String sql = "SELECT id, nome, email, senha_hash, perfil, ativo FROM usuarios WHERE lower(email) = ?";
        try (Connection connection = PostgresConnectionFactory.open();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, email.trim().toLowerCase(Locale.ROOT));
            try (ResultSet result = statement.executeQuery()) {
                if (!result.next()) return null;
                return new Usuario(result.getLong("id"), result.getString("nome"), result.getString("email"),
                        result.getString("senha_hash"), result.getString("perfil"), result.getBoolean("ativo"));
            }
        }
    }
}
