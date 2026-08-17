package jp.example.library.controller;

import jp.example.library.config.GlobalExceptionHandler;
import jp.example.library.config.SecurityConfig;
import jp.example.library.dto.LoanListResponse;
import jp.example.library.dto.LoanListResponse.LoanItem;
import jp.example.library.dto.UserListResponse;
import jp.example.library.dto.UserListResponse.UserSummary;
import jp.example.library.security.JwtAuthFilter;
import jp.example.library.security.JwtUtil;
import jp.example.library.service.LoanService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.List;

import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(LoanController.class)
@Import({SecurityConfig.class, JwtAuthFilter.class, JwtUtil.class, GlobalExceptionHandler.class})
@TestPropertySource(properties = {
    "app.jwt.signing-key=test-secret-key-at-least-32-characters-long",
    "app.jwt.expiration-ms=3600000"
})
class LoanControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private LoanService loanService;

    @Autowired
    private JwtUtil jwtUtil;

    private String userToken() {
        return "Bearer " + jwtUtil.generateToken("user01", "USER");
    }

    private String adminToken() {
        return "Bearer " + jwtUtil.generateToken("admin", "ADMIN");
    }

    private LoanListResponse sampleLoans() {
        return new LoanListResponse(1, List.of(new LoanItem(
                1, 1, "吾輩は猫である", 1, "中央図書館",
                LocalDate.parse("2026-08-05"), LocalDate.parse("2026-08-19"),
                null, "BORROWED")));
    }

    @Test
    void getMyLoans_認証済みユーザーは200と自身の履歴を返す() throws Exception {
        when(loanService.getMyLoans("user01")).thenReturn(sampleLoans());

        mockMvc.perform(get("/api/loans/me")
                .header("Authorization", userToken()))
               .andExpect(status().isOk())
               .andExpect(jsonPath("$.totalCount").value(1))
               .andExpect(jsonPath("$.loans[0].title").value("吾輩は猫である"));
    }

    @Test
    void getMyLoans_認証なしは401を返す() throws Exception {
        mockMvc.perform(get("/api/loans/me"))
               .andExpect(status().isUnauthorized());
    }

    @Test
    void getUsers_管理者は200を返す() throws Exception {
        when(loanService.getUsers()).thenReturn(
                new UserListResponse(List.of(new UserSummary(2, "user01", "USER"))));

        mockMvc.perform(get("/api/loans/users")
                .header("Authorization", adminToken()))
               .andExpect(status().isOk())
               .andExpect(jsonPath("$.users[0].username").value("user01"));
    }

    @Test
    void getUsers_一般ユーザーは403を返す() throws Exception {
        mockMvc.perform(get("/api/loans/users")
                .header("Authorization", userToken()))
               .andExpect(status().isForbidden());
        verify(loanService, never()).getUsers();
    }

    @Test
    void getUserLoans_管理者は200を返す() throws Exception {
        when(loanService.getUserLoans(2)).thenReturn(sampleLoans());

        mockMvc.perform(get("/api/loans/users/2")
                .header("Authorization", adminToken()))
               .andExpect(status().isOk())
               .andExpect(jsonPath("$.loans[0].title").value("吾輩は猫である"));
    }

    @Test
    void getUserLoans_一般ユーザーは403を返す() throws Exception {
        mockMvc.perform(get("/api/loans/users/2")
                .header("Authorization", userToken()))
               .andExpect(status().isForbidden());
        verify(loanService, never()).getUserLoans(anyInt());
    }
}
