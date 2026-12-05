package apo2.service;

public final class DuplicateCpfException extends RuntimeException {
    private static final long serialVersionUID = 1L;

    public DuplicateCpfException() { super("Já existe um motorista cadastrado com este CPF."); }
}
