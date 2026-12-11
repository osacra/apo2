package apo2.service;

import apo2.model.SolicitacaoLiberacao;
import apo2.repository.SolicitacaoLiberacaoRepository;
import java.sql.SQLException;
import java.util.List;
import java.util.Objects;

/** Regras de solicitação com proprietário obtido exclusivamente da identidade autenticada. */
public final class SolicitacaoLiberacaoService {
    private final SolicitacaoLiberacaoRepository repository;

    public SolicitacaoLiberacaoService() { this(new SolicitacaoLiberacaoRepository()); }

    public SolicitacaoLiberacaoService(SolicitacaoLiberacaoRepository repository) {
        this.repository = Objects.requireNonNull(repository);
    }

    public SolicitacaoLiberacao criar(long motoristaId, long usuarioId, String finalidade) throws SQLException {
        if (motoristaId <= 0) throw new InputValidationException("motoristaId deve ser um inteiro positivo.");
        if (usuarioId <= 0) throw new InputValidationException("O usuário autenticado é inválido.");
        String validada = validarFinalidade(finalidade);
        SolicitacaoLiberacao created = repository.criar(motoristaId, usuarioId, validada);
        if (created == null) throw new ResourceNotFoundException("Motorista não encontrado.");
        return created;
    }

    public List<SolicitacaoLiberacao> listar(long usuarioId, boolean administrador) throws SQLException {
        if (usuarioId <= 0) throw new InputValidationException("O usuário autenticado é inválido.");
        return administrador ? repository.listarTodas() : repository.listarPorUsuario(usuarioId);
    }

    public SolicitacaoLiberacao buscar(long id, long usuarioId, boolean administrador) throws SQLException {
        if (id <= 0) throw new InputValidationException("O id deve ser um inteiro positivo.");
        if (usuarioId <= 0) throw new InputValidationException("O usuário autenticado é inválido.");
        SolicitacaoLiberacao found = administrador
                ? repository.buscarPorIdAdmin(id)
                : repository.buscarPorId(id, usuarioId);
        if (found == null) throw new ResourceNotFoundException("Solicitação de liberação não encontrada.");
        return found;
    }

    static String validarFinalidade(String finalidade) {
        String value = finalidade == null ? "" : finalidade.trim();
        if (value.codePointCount(0, value.length()) < 3 || value.length() > 2000) {
            throw new InputValidationException("A finalidade deve conter entre 3 e 2000 caracteres.");
        }
        return value;
    }
}
