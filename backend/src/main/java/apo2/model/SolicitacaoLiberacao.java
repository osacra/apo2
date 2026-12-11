package apo2.model;

/** Solicitação persistida, associada ao motorista e ao usuário que a criou. */
public final class SolicitacaoLiberacao {
    private final long id;
    private final long motoristaId;
    private final long usuarioId;
    private final String motoristaNome;
    private final String finalidade;
    private final String status;
    private final String criadaEm;

    public SolicitacaoLiberacao(long id, long motoristaId, long usuarioId, String motoristaNome,
            String finalidade, String status, String criadaEm) {
        this.id = id;
        this.motoristaId = motoristaId;
        this.usuarioId = usuarioId;
        this.motoristaNome = motoristaNome;
        this.finalidade = finalidade;
        this.status = status;
        this.criadaEm = criadaEm;
    }

    public long getId() { return id; }
    public long getMotoristaId() { return motoristaId; }
    public long getUsuarioId() { return usuarioId; }
    public String getMotoristaNome() { return motoristaNome; }
    public String getFinalidade() { return finalidade; }
    public String getStatus() { return status; }
    public String getCriadaEm() { return criadaEm; }
}
