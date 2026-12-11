package apo2.model;

import java.util.UUID;

/** Metadados de anexo; storageKey é interno e não deve ser enviado ao cliente. */
public final class ArquivoMotorista {
    private final long id;
    private final long motoristaId;
    private final UUID storageKey;
    private final String nomeOriginal;
    private final String mimeType;
    private final long tamanhoBytes;
    private final String sha256;
    private final String criadoEm;

    public ArquivoMotorista(long id, long motoristaId, UUID storageKey, String nomeOriginal,
            String mimeType, long tamanhoBytes, String sha256, String criadoEm) {
        this.id = id;
        this.motoristaId = motoristaId;
        this.storageKey = storageKey;
        this.nomeOriginal = nomeOriginal;
        this.mimeType = mimeType;
        this.tamanhoBytes = tamanhoBytes;
        this.sha256 = sha256;
        this.criadoEm = criadoEm;
    }

    public long getId() { return id; }
    public long getMotoristaId() { return motoristaId; }
    public UUID getStorageKey() { return storageKey; }
    public String getNomeOriginal() { return nomeOriginal; }
    public String getMimeType() { return mimeType; }
    public long getTamanhoBytes() { return tamanhoBytes; }
    public String getSha256() { return sha256; }
    public String getCriadoEm() { return criadoEm; }
}
