package apo2.model;

/** Representação persistida da solicitação de liberação neste recorte da API. */
public final class SolicitacaoLiberacao {
    private final long id;
    private final long motoristaId;
    private final String motoristaNome;
    private final String finalidade;
    private final String status;
    private final String criadaEm;

    public SolicitacaoLiberacao(long id, long motoristaId, String motoristaNome,
            String finalidade, String status, String criadaEm) {
        this.id = id;
        this.motoristaId = motoristaId;
        this.motoristaNome = motoristaNome;
        this.finalidade = finalidade;
        this.status = status;
        this.criadaEm = criadaEm;
    }

    public long getId() { return id; }
    public long getMotoristaId() { return motoristaId; }
    public String getMotoristaNome() { return motoristaNome; }
    public String getFinalidade() { return finalidade; }
    public String getStatus() { return status; }
    public String getCriadaEm() { return criadaEm; }
}
