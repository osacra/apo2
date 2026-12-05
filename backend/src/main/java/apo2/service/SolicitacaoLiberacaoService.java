package apo2.service;

import apo2.model.SolicitacaoLiberacao;
import apo2.repository.SolicitacaoLiberacaoRepository;
import java.sql.SQLException;
import java.util.Objects;

/** Regras do recorte mínimo: finalidade, motorista existente e status inicial persistido. */
public final class SolicitacaoLiberacaoService {
    private final SolicitacaoLiberacaoRepository repository;

    public SolicitacaoLiberacaoService() { this(new SolicitacaoLiberacaoRepository()); }

    public SolicitacaoLiberacaoService(SolicitacaoLiberacaoRepository repository) {
        this.repository = Objects.requireNonNull(repository);
    }

    public SolicitacaoLiberacao criar(long motoristaId, String finalidade) throws SQLException {
        if (motoristaId <= 0) throw new InputValidationException("motoristaId deve ser um inteiro positivo.");
        String validada = validarFinalidade(finalidade);
        SolicitacaoLiberacao created = repository.criar(motoristaId, validada);
        if (created == null) throw new ResourceNotFoundException("Motorista não encontrado.");
        return created;
    }

    public SolicitacaoLiberacao buscar(long id) throws SQLException {
        if (id <= 0) throw new InputValidationException("O id deve ser um inteiro positivo.");
        SolicitacaoLiberacao found = repository.buscarPorId(id);
        if (found == null) throw new ResourceNotFoundException("Solicitação de liberação não encontrada.");
        return found;
    }

    static String validarFinalidade(String finalidade) {
        String value = finalidade == null ? "" : finalidade.trim();
        if (value.codePointCount(0, value.length()) < 3) {
            throw new InputValidationException("A finalidade deve conter pelo menos 3 caracteres.");
        }
        return value;
    }
}
