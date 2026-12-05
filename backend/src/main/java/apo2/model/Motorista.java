package apo2.model;

/** Representação persistida do motorista exposta pela API. */
public final class Motorista {
    private final long id;
    private final String nome;
    private final String cpf;

    public Motorista(long id, String nome, String cpf) {
        this.id = id;
        this.nome = nome;
        this.cpf = cpf;
    }

    public long getId() { return id; }
    public String getNome() { return nome; }
    public String getCpf() { return cpf; }
}
