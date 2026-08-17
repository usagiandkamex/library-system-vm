package jp.example.library.service;

import jp.example.library.dto.LoginResponse;
import jp.example.library.repository.UserRepository;
import jp.example.library.security.JwtUtil;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.OffsetDateTime;
import java.util.Optional;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final JwtUtil jwtUtil;
    private final PasswordEncoder passwordEncoder;

    public AuthService(UserRepository userRepository, JwtUtil jwtUtil, PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.jwtUtil = jwtUtil;
        this.passwordEncoder = passwordEncoder;
    }

    /**
     * ユーザー認証を行い、成功時は JWT を返す。
     * SC-005: 失敗時は必ず空を返す（存在有無を明かさない）。
     */
    @Transactional
    public Optional<LoginResponse> login(String username, String password) {
        return userRepository.findByUsername(username)
                .filter(user -> passwordEncoder.matches(password, user.getPasswordHash()))
                .map(user -> {
                    user.setLastLoginAt(OffsetDateTime.now());
                    userRepository.save(user);
                    String token = jwtUtil.generateToken(username, user.getRole());
                    return new LoginResponse(token, jwtUtil.extractExpiration(token), user.getRole());
                });
    }
}
