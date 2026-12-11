package apo2.model;

/** Usuário do APO2; o hash é interno à autenticação e nunca compõe uma resposta pública. */
public final class Usuario {
    private final long id;
    private final String nome;
    private final String email;
    private final String senhaHash;
    private final String perfil;
    private final boolean ativo;

    public Usuario(long id, String nome, String email, String senhaHash, String perfil, boolean ativo) {
        this.id = id;
        this.nome = nome;
        this.email = email;
        this.senhaHash = senhaHash;
        this.perfil = perfil;
        this.ativo = ativo;
    }

    public long getId() { return id; }
    public String getNome() { return nome; }
    public String getEmail() { return email; }
    public String getSenhaHash() { return senhaHash; }
    public String getPerfil() { return perfil; }
    public boolean isAtivo() { return ativo; }
}
