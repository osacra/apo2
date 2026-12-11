package apo2.service;

/** Erro de domínio mapeado pelo controller para HTTP 413. */
public final class UploadTooLargeException extends RuntimeException {
    private static final long serialVersionUID = 1L;
    public UploadTooLargeException(String message) { super(message); }
}
