package apo2;

import database.DBConnection;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import utils.Config;

/**
 * Integration probe for the ZTF_J2EE static PostgreSQL connection path.
 * Uses only a temporary table and rolls its transaction back.
 */
public final class PostgresSmokeTest {

    private PostgresSmokeTest() {}

    public static void main(String[] args) throws Exception {
        if (args.length != 1) {
            throw new IllegalArgumentException("Uso: PostgresSmokeTest <config-example.json>");
        }

        Config.setConfigPath(args[0]);
        setFromEnvironment("PGHOST", "database.connections.pgsql.host", "127.0.0.1");
        setFromEnvironment("PGDATABASE", "database.connections.pgsql.dbname", "");
        setFromEnvironment("PGUSER", "database.connections.pgsql.user", "");
        Config.set("database.connections.pgsql.port", portFromEnvironment());
        Config.set("database.connections.pgsql.driver", "pgsql");
        Config.set("database.default", "pgsql");
        Config.set("database.connections.pgsql.password", valueOrEmpty("PGPASSWORD"));

        Connection connection = DBConnection.getStaticConnection();
        try {
            String product = connection.getMetaData().getDatabaseProductName();
            String version = connection.getMetaData().getDatabaseProductVersion();
            if (!"PostgreSQL".equalsIgnoreCase(product)) {
                throw new AssertionError("Driver conectado a produto inesperado: " + product);
            }

            connection.setAutoCommit(false);
            try (Statement statement = connection.createStatement()) {
                statement.execute("CREATE TEMP TABLE apo2_jdbc_probe (id integer PRIMARY KEY, payload text NOT NULL) ON COMMIT DROP");
            }

            try (PreparedStatement insert = connection.prepareStatement(
                    "INSERT INTO apo2_jdbc_probe (id, payload) VALUES (?, ?)")) {
                insert.setInt(1, 1);
                insert.setString(2, "prepared statement ok");
                if (insert.executeUpdate() != 1) {
                    throw new AssertionError("INSERT preparado não afetou exatamente uma linha");
                }
            }

            try (PreparedStatement select = connection.prepareStatement(
                    "SELECT payload FROM apo2_jdbc_probe WHERE id = ?")) {
                select.setInt(1, 1);
                try (ResultSet result = select.executeQuery()) {
                    if (!result.next() || !"prepared statement ok".equals(result.getString(1)) || result.next()) {
                        throw new AssertionError("Leitura JDBC preparada retornou resultado inesperado");
                    }
                }
            }

            connection.rollback();
            try (Statement statement = connection.createStatement();
                 ResultSet result = statement.executeQuery("SELECT to_regclass('pg_temp.apo2_jdbc_probe')")) {
                if (!result.next() || result.getString(1) != null) {
                    throw new AssertionError("Tabela temporária persistiu após rollback");
                }
            }

            System.out.println("postgres_jdbc=passed");
            System.out.println("prepared_statement=passed");
            System.out.println("transaction_rollback=passed");
            System.out.println("postgres_version=" + version.replace('\n', ' '));
        } finally {
            DBConnection.closeAll();
        }
    }

    private static void setFromEnvironment(String environment, String configKey, String defaultValue) {
        String value = System.getenv(environment);
        Config.set(configKey, value == null || value.isBlank() ? defaultValue : value);
    }

    private static int portFromEnvironment() {
        String value = System.getenv("PGPORT");
        return value == null || value.isBlank() ? 5432 : Integer.parseInt(value);
    }

    private static String valueOrEmpty(String environment) {
        String value = System.getenv(environment);
        return value == null ? "" : value;
    }
}
