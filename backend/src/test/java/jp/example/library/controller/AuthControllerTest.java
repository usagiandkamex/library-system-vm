package jp.example.library.controller;

import jp.example.library.config.GlobalExceptionHandler;
import jp.example.library.config.SecurityConfig;
import jp.example.library.dto.LoginResponse;
import jp.example.library.security.JwtAuthFilter;
import jp.example.library.security.JwtUtil;
import jp.example.library.service.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

import java.time.OffsetDateTime;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(AuthController.class)
@Import({SecurityConfig.class, JwtAuthFilter.class, JwtUtil.class, GlobalExceptionHandler.class})
@TestPropertySource(properties = {
    "app.jwt.signing-key=test-secret-key-at-least-32-characters-long",
    "app.jwt.expiration-ms=3600000"
})
class AuthControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private AuthService authService;

    @Autowired
    private JwtUtil jwtUtil;

    @Test
    void login_正常系_200とJWTを返す() throws Exception {
        var response = new LoginResponse(
                jwtUtil.generateToken("user01", "USER"),
                OffsetDateTime.now().plusHours(1),
                "USER");
        when(authService.login("user01", "Password@123")).thenReturn(Optional.of(response));

        mockMvc.perform(post("/api/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"username":"user01","password":"Password@123"}
                        """))
               .andExpect(status().isOk())
               .andExpect(jsonPath("$.token").isNotEmpty())
               .andExpect(jsonPath("$.expiresAt").isNotEmpty());
    }

    @Test
    void login_誤パスワード_401を返す() throws Exception {
        when(authService.login("user01", "WrongPassword")).thenReturn(Optional.empty());

        mockMvc.perform(post("/api/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"username":"user01","password":"WrongPassword"}
                        """))
               .andExpect(status().isUnauthorized())
               .andExpect(jsonPath("$.message").value("ユーザー名またはパスワードが正しくありません"));
    }

    @Test
    void login_存在しないユーザー_401を返す_SC005準拠() throws Exception {
        // SC-005: 統一エラーメッセージのみ（ユーザー存在有無を明かさない）
        when(authService.login("nonexistent", "Password@123")).thenReturn(Optional.empty());

        mockMvc.perform(post("/api/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"username":"nonexistent","password":"Password@123"}
                        """))
               .andExpect(status().isUnauthorized())
               .andExpect(jsonPath("$.message").value("ユーザー名またはパスワードが正しくありません"));
    }

    @Test
    void login_バリデーションエラー_400を返す() throws Exception {
        mockMvc.perform(post("/api/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"username":"","password":""}
                        """))
               .andExpect(status().isBadRequest());
    }

    @Test
    void logout_認証済みで200を返す() throws Exception {
        String token = jwtUtil.generateToken("user01", "USER");

        mockMvc.perform(post("/api/auth/logout")
                .header("Authorization", "Bearer " + token))
               .andExpect(status().isOk());
    }
}
