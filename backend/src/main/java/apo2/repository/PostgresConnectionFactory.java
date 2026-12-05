package apo2.repository;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;

/** Abre uma conexão PostgreSQL independente por chamada, sem estado compartilhado. */
public final class PostgresConnectionFactory {
    private PostgresConnectionFactory() {}

    public static Connection open() throws SQLException {
        try {
            // Tomcat isola o classloader da aplicação; registre o driver incluído no WAR.
            Class.forName("org.postgresql.Driver");
        } catch (ClassNotFoundException e) {
            throw new SQLException("Driver JDBC PostgreSQL não encontrado no classpath da aplicação.", e);
        }
        String host = required("PGHOST");
        String database = required("PGDATABASE");
        String user = required("PGUSER");
        String port = valueOrDefault("PGPORT", "5432");
        String password = System.getenv("PGPASSWORD");
        if (password == null) password = "";

        Properties properties = new Properties();
        properties.setProperty("user", user);
        properties.setProperty("password", password);
        String url = "jdbc:postgresql://" + host + ":" + port + "/" + database;
        return DriverManager.getConnection(url, properties);
    }

    private static String required(String name) {
        String value = System.getenv(name);
        if (value == null || value.isBlank()) {
            throw new IllegalStateException("Variável de ambiente obrigatória ausente: " + name);
        }
        return value;
    }

    private static String valueOrDefault(String name, String defaultValue) {
        String value = System.getenv(name);
        return value == null || value.isBlank() ? defaultValue : value;
    }
}
