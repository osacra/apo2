package apo2.service;

import apo2.model.Motorista;
import apo2.repository.MotoristaRepository;
import java.sql.SQLException;
import java.util.List;
import java.util.Objects;

/** Valida regras do recorte antes de delegar persistência ao repository. */
public final class MotoristaService {
    private final MotoristaRepository repository;

    public MotoristaService() { this(new MotoristaRepository()); }

    public MotoristaService(MotoristaRepository repository) {
        this.repository = Objects.requireNonNull(repository);
    }

    public List<Motorista> listar() throws SQLException { return repository.listar(); }

    public Motorista criar(String nome, String cpf) throws SQLException {
        String nomeValidado = validarNome(nome);
        String cpfValidado = normalizarEValidarCpf(cpf);
        try {
            return repository.criar(nomeValidado, cpfValidado);
        } catch (SQLException e) {
            if ("23505".equals(e.getSQLState())) throw new DuplicateCpfException();
            throw e;
        }
    }

    static String validarNome(String nome) {
        String value = nome == null ? "" : nome.trim();
        if (value.isEmpty()) throw new InputValidationException("O nome do motorista é obrigatório.");
        return value;
    }

    static String normalizarEValidarCpf(String cpf) {
        if (cpf == null || !cpf.matches("[0-9.\\-\\s]+")) {
            throw new InputValidationException("O CPF deve conter somente dígitos e pontuação padrão.");
        }
        String normalized = cpf == null ? "" : cpf.replaceAll("[^0-9]", "");
        if (!normalized.matches("[0-9]{11}")) {
            throw new InputValidationException("O CPF deve conter 11 dígitos.");
        }
        return normalized;
    }
}
