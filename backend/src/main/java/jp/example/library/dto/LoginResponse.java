package jp.example.library.dto;

import java.time.OffsetDateTime;

public class LoginResponse {

    private String token;
    private OffsetDateTime expiresAt;
    private String role;

    public LoginResponse(String token, OffsetDateTime expiresAt, String role) {
        this.token = token;
        this.expiresAt = expiresAt;
        this.role = role;
    }

    public String getToken() { return token; }
    public OffsetDateTime getExpiresAt() { return expiresAt; }
    public String getRole() { return role; }
}
