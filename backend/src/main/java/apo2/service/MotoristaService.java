package apo2.service;

import apo2.model.Motorista;
import apo2.repository.MotoristaRepository;
import java.sql.SQLException;
import java.util.List;
import java.util.Objects;

/** Valida regras do domínio antes de delegar persistência ao repository. */
public final class MotoristaService {
    private final MotoristaRepository repository;

    public MotoristaService() { this(new MotoristaRepository()); }

    public MotoristaService(MotoristaRepository repository) { this.repository = Objects.requireNonNull(repository); }

    public List<Motorista> listar() throws SQLException { return repository.listar(); }

    public Motorista buscar(long id) throws SQLException {
        if (id <= 0) throw new InputValidationException("O id do motorista deve ser um inteiro positivo.");
        Motorista found = repository.buscarPorId(id);
        if (found == null) throw new ResourceNotFoundException("Motorista não encontrado.");
        return found;
    }

    public Motorista criar(String nome, String cpf) throws SQLException {
        String nomeValidado = validarNome(nome);
        String cpfValidado = normalizarEValidarCpf(cpf);
        try { return repository.criar(nomeValidado, cpfValidado); }
        catch (SQLException e) { throw translateCpfConflict(e); }
    }

    public Motorista atualizar(long id, String nome, String cpf) throws SQLException {
        if (id <= 0) throw new InputValidationException("O id do motorista deve ser um inteiro positivo.");
        String nomeValidado = validarNome(nome);
        String cpfValidado = normalizarEValidarCpf(cpf);
        try {
            Motorista updated = repository.atualizar(id, nomeValidado, cpfValidado);
            if (updated == null) throw new ResourceNotFoundException("Motorista não encontrado.");
            return updated;
        } catch (SQLException e) { throw translateCpfConflict(e); }
    }

    public void excluir(long id) throws SQLException {
        if (id <= 0) throw new InputValidationException("O id do motorista deve ser um inteiro positivo.");
        if (!repository.excluir(id)) throw new ResourceNotFoundException("Motorista não encontrado.");
    }

    private static SQLException translateCpfConflict(SQLException e) {
        if ("23505".equals(e.getSQLState())) throw new DuplicateCpfException();
        return e;
    }

    static String validarNome(String nome) {
        String value = nome == null ? "" : nome.trim();
        if (value.isEmpty() || value.length() > 160) {
            throw new InputValidationException("O nome do motorista deve conter entre 1 e 160 caracteres.");
        }
        return value;
    }

    static String normalizarEValidarCpf(String cpf) {
        if (cpf == null || !cpf.matches("[0-9.\\-\\s]+")) {
            throw new InputValidationException("O CPF deve conter somente dígitos e pontuação padrão.");
        }
        String normalized = cpf.replaceAll("[^0-9]", "");
        if (!normalized.matches("[0-9]{11}")) throw new InputValidationException("O CPF deve conter 11 dígitos.");
        return normalized;
    }
}
