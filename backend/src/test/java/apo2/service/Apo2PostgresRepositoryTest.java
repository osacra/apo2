package apo2.service;

import apo2.model.Motorista;
import apo2.model.SolicitacaoLiberacao;
import apo2.model.Usuario;
import apo2.repository.PostgresConnectionFactory;
import apo2.repository.UsuarioRepository;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.util.List;

/** Integração standalone. Requer opt-in, migrations V1/V2 e banco terminado em _test. */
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
        UsuarioRepository usuarios = new UsuarioRepository();
        AuthService auth = new AuthService(usuarios);
        Usuario admin = usuarios.buscarPorEmail("admin@apo2.local");
        Usuario user = usuarios.buscarPorEmail("usuario@apo2.local");
        if (admin == null || !"ADMIN".equals(admin.getPerfil()) || user == null || !"USUARIO".equals(user.getPerfil())) {
            throw new AssertionError("Contas seed Admin/Usuário não foram persistidas corretamente");
        }
        if (auth.autenticar("admin@apo2.local", "Adm1n@APO2-2026") == null
                || auth.autenticar("usuario@apo2.local", "User@APO2-2026!") == null
                || auth.autenticar("usuario@apo2.local", "senha-incorreta") != null) {
            throw new AssertionError("Validação de credenciais seed retornou resultado inesperado");
        }

        String cpf = String.format("%011d", Math.floorMod(System.nanoTime(), 100_000_000_000L));
        String cpfAtualizado = String.format("%011d", Math.floorMod(System.nanoTime() + 1, 100_000_000_000L));
        Motorista motorista = null;
        try {
            motorista = motoristas.criar("Teste APO2 integração", cpf);
            long motoristaId = motorista.getId();
            if (!cpf.equals(motorista.getCpf())) throw new AssertionError("CPF não foi persistido normalizado");

            try {
                motoristas.criar("Outro teste", cpf);
                throw new AssertionError("CPF duplicado deveria ser rejeitado");
            } catch (DuplicateCpfException expected) {
                // A restrição UNIQUE foi respeitada.
            }

            Motorista updated = motoristas.atualizar(motoristaId, "Motorista APO2 atualizado", cpfAtualizado);
            if (!"Motorista APO2 atualizado".equals(updated.getNome()) || !cpfAtualizado.equals(updated.getCpf())) {
                throw new AssertionError("CRUD de atualização não persistiu os valores novos");
            }
            if (!hasMotoristaId(motoristas.listar(), motoristaId)) {
                throw new AssertionError("Motorista criado não aparece na listagem");
            }

            SolicitacaoLiberacao userRequest = solicitacoes.criar(motoristaId, user.getId(), "Solicitação do usuário teste");
            SolicitacaoLiberacao adminRequest = solicitacoes.criar(motoristaId, admin.getId(), "Solicitação administrativa teste");
            SolicitacaoLiberacao loaded = solicitacoes.buscar(userRequest.getId(), user.getId(), false);
            if (loaded.getId() != userRequest.getId() || loaded.getUsuarioId() != user.getId()
                    || !"Motorista APO2 atualizado".equals(loaded.getMotoristaNome())
                    || !"SOLICITADA".equals(loaded.getStatus()) || loaded.getCriadaEm() == null) {
                throw new AssertionError("Solicitação persistida ou associação de proprietário incorreta");
            }
            List<SolicitacaoLiberacao> userRows = solicitacoes.listar(user.getId(), false);
            if (!hasRequestId(userRows, userRequest.getId()) || hasRequestId(userRows, adminRequest.getId())) {
                throw new AssertionError("Listagem de usuário não foi isolada pelo proprietário");
            }
            try {
                solicitacoes.buscar(userRequest.getId(), admin.getId(), false);
                throw new AssertionError("Usuário diferente não deveria ler solicitação alheia");
            } catch (ResourceNotFoundException expected) {
                // A consulta por proprietário não revela a existência do recurso alheio.
            }
            if (solicitacoes.buscar(userRequest.getId(), admin.getId(), true).getId() != userRequest.getId()
                    || !hasRequestId(solicitacoes.listar(admin.getId(), true), userRequest.getId())) {
                throw new AssertionError("Perfil Admin não recebeu acesso administrativo às solicitações");
            }

            try {
                solicitacoes.criar(Long.MAX_VALUE, user.getId(), "Motorista inexistente");
                throw new AssertionError("Motorista inexistente deveria ser rejeitado");
            } catch (ResourceNotFoundException expected) {
                // O service evita criar solicitação sem motorista.
            }
            try (Connection connection = PostgresConnectionFactory.open();
                 PreparedStatement invalidForeignKey = connection.prepareStatement(
                         "INSERT INTO solicitacoes_liberacao (motorista_id, usuario_id, finalidade) VALUES (?, ?, ?)")) {
                invalidForeignKey.setLong(1, Long.MAX_VALUE);
                invalidForeignKey.setLong(2, user.getId());
                invalidForeignKey.setString(3, "Tentativa de vínculo inválido");
                try {
                    invalidForeignKey.executeUpdate();
                    throw new AssertionError("A constraint FK deveria rejeitar motorista inexistente");
                } catch (SQLException expected) {
                    if (!"23503".equals(expected.getSQLState())) throw expected;
                }
            }
            try {
                solicitacoes.buscar(Long.MAX_VALUE, user.getId(), false);
                throw new AssertionError("ID inexistente deveria ser rejeitado");
            } catch (ResourceNotFoundException expected) {
                // ID não persistido.
            }

            System.out.println("apo2_authentication_postgres=passed");
            System.out.println("apo2_driver_crud_postgres=passed");
            System.out.println("apo2_request_owner_isolation_postgres=passed");
            System.out.println("apo2_foreign_key_postgres=passed");
        } finally {
            if (motorista != null) {
                try (Connection connection = PostgresConnectionFactory.open()) {
                    try (PreparedStatement deleteFiles = connection.prepareStatement(
                            "DELETE FROM arquivos_motorista WHERE motorista_id = ?")) {
                        deleteFiles.setLong(1, motorista.getId());
                        deleteFiles.executeUpdate();
                    }
                    try (PreparedStatement deleteRequests = connection.prepareStatement(
                            "DELETE FROM solicitacoes_liberacao WHERE motorista_id = ?")) {
                        deleteRequests.setLong(1, motorista.getId());
                        deleteRequests.executeUpdate();
                    }
                }
                motoristas.excluir(motorista.getId());
            }
        }
    }

    private static boolean hasMotoristaId(List<Motorista> rows, long id) {
        for (Motorista row : rows) if (row.getId() == id) return true;
        return false;
    }

    private static boolean hasRequestId(List<SolicitacaoLiberacao> rows, long id) {
        for (SolicitacaoLiberacao row : rows) if (row.getId() == id) return true;
        return false;
    }
}
