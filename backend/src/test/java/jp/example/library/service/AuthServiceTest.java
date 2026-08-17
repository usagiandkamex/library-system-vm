package jp.example.library.service;

import jp.example.library.model.User;
import jp.example.library.repository.UserRepository;
import jp.example.library.security.JwtUtil;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.Optional;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private JwtUtil jwtUtil;

    @Mock
    private PasswordEncoder passwordEncoder;

    @InjectMocks
    private AuthService authService;

    private User sampleUser;

    @BeforeEach
    void setUp() {
        sampleUser = new User();
        sampleUser.setUserId(1);
        sampleUser.setUsername("user01");
        sampleUser.setPasswordHash("$2b$12$hashedpassword");
        sampleUser.setRole("USER");
    }

    @Test
    void login_正常系_JWTトークンが返される() {
        when(userRepository.findByUsername("user01")).thenReturn(Optional.of(sampleUser));
        when(passwordEncoder.matches("Password@123", "$2b$12$hashedpassword")).thenReturn(true);
        when(jwtUtil.generateToken("user01", "USER")).thenReturn("mock.jwt.token");
        when(jwtUtil.extractExpiration("mock.jwt.token"))
                .thenReturn(java.time.OffsetDateTime.now().plusHours(1));

        var result = authService.login("user01", "Password@123");

        assertThat(result).isPresent();
        assertThat(result.get().getToken()).isEqualTo("mock.jwt.token");
        assertThat(result.get().getExpiresAt()).isNotNull();
    }

    @Test
    void login_誤パスワード_Emptyを返す() {
        when(userRepository.findByUsername("user01")).thenReturn(Optional.of(sampleUser));
        when(passwordEncoder.matches("WrongPassword", "$2b$12$hashedpassword")).thenReturn(false);

        var result = authService.login("user01", "WrongPassword");

        assertThat(result).isEmpty();
        // JWT は生成されない
        verify(jwtUtil, never()).generateToken(any(), any());
    }

    @Test
    void login_存在しないユーザー_Emptyを返す() {
        when(userRepository.findByUsername("unknown")).thenReturn(Optional.empty());

        var result = authService.login("unknown", "Password@123");

        assertThat(result).isEmpty();
    }

    @Test
    void login_ユーザー存在確認とパスワード検証後にlastLoginAtが更新される() {
        when(userRepository.findByUsername("user01")).thenReturn(Optional.of(sampleUser));
        when(passwordEncoder.matches(any(), any())).thenReturn(true);
        when(jwtUtil.generateToken(any(), any())).thenReturn("mock.token");
        when(jwtUtil.extractExpiration(any())).thenReturn(java.time.OffsetDateTime.now().plusHours(1));

        authService.login("user01", "Password@123");

        verify(userRepository).save(argThat(u -> u.getLastLoginAt() != null));
    }
}
