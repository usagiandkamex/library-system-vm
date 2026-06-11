package jp.example.library.dto;

import java.time.OffsetDateTime;

public class LoginResponse {

    private String token;
    private OffsetDateTime expiresAt;

    public LoginResponse(String token, OffsetDateTime expiresAt) {
        this.token = token;
        this.expiresAt = expiresAt;
    }

    public String getToken() { return token; }
    public OffsetDateTime getExpiresAt() { return expiresAt; }
}
