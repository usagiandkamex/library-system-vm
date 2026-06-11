package jp.example.library.controller;

import jakarta.validation.Valid;
import jp.example.library.dto.LoginRequest;
import jp.example.library.service.AuthService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    /**
     * POST /api/auth/login
     * 認証成功: 200 + JWT
     * 認証失敗: 401 + 統一エラーメッセージ（SC-005 準拠）
     */
    @PostMapping("/login")
    public ResponseEntity<?> login(@Valid @RequestBody LoginRequest request) {
        return authService.login(request.getUsername(), request.getPassword())
                .<ResponseEntity<?>>map(ResponseEntity::ok)
                .orElseGet(() -> ResponseEntity.status(401).body(
                        Map.of("message", "ユーザー名またはパスワードが正しくありません")));
    }

    /**
     * POST /api/auth/logout
     * Stateless JWT のため、サーバー側は何もしない（クライアントが token を削除する）
     */
    @PostMapping("/logout")
    public ResponseEntity<Void> logout() {
        return ResponseEntity.ok().build();
    }
}
