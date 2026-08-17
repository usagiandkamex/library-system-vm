package jp.example.library.controller;

import jp.example.library.config.GlobalExceptionHandler;
import jp.example.library.config.SecurityConfig;
import jp.example.library.dto.ReservationListResponse;
import jp.example.library.dto.ReservationListResponse.ReservationItem;
import jp.example.library.exception.DuplicateReservationException;
import jp.example.library.exception.ForbiddenOperationException;
import jp.example.library.security.JwtAuthFilter;
import jp.example.library.security.JwtUtil;
import jp.example.library.service.ReservationService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.List;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(ReservationController.class)
@Import({SecurityConfig.class, JwtAuthFilter.class, JwtUtil.class, GlobalExceptionHandler.class})
@TestPropertySource(properties = {
    "app.jwt.signing-key=test-secret-key-at-least-32-characters-long",
    "app.jwt.expiration-ms=3600000"
})
class ReservationControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private ReservationService reservationService;

    @Autowired
    private JwtUtil jwtUtil;

    private String userToken() {
        return "Bearer " + jwtUtil.generateToken("user01", "USER");
    }

    private String adminToken() {
        return "Bearer " + jwtUtil.generateToken("admin", "ADMIN");
    }

    private ReservationItem sampleItem() {
        return new ReservationItem(5, 2, "user01", 12, 1, "吾輩は猫である",
                1, "サンプル市中央図書館", LocalDate.parse("2026-08-17"), "PENDING");
    }

    @Test
    void create_認証ユーザーは201を返す() throws Exception {
        when(reservationService.createReservation(eq("user01"), eq(12))).thenReturn(sampleItem());

        mockMvc.perform(post("/api/reservations")
                .header("Authorization", userToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"collectionId":12}
                        """))
               .andExpect(status().isCreated())
               .andExpect(jsonPath("$.status").value("PENDING"));
    }

    @Test
    void create_認証なしは401を返す() throws Exception {
        mockMvc.perform(post("/api/reservations")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"collectionId":12}
                        """))
               .andExpect(status().isUnauthorized());
    }

    @Test
    void create_重複は409を返す() throws Exception {
        when(reservationService.createReservation(anyString(), anyInt()))
                .thenThrow(new DuplicateReservationException("この蔵書は既に予約済みです。"));

        mockMvc.perform(post("/api/reservations")
                .header("Authorization", userToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"collectionId":12}
                        """))
               .andExpect(status().isConflict());
    }

    @Test
    void getMyReservations_認証ユーザーは200を返す() throws Exception {
        when(reservationService.getMyReservations("user01"))
                .thenReturn(new ReservationListResponse(1, List.of(sampleItem())));

        mockMvc.perform(get("/api/reservations/me")
                .header("Authorization", userToken()))
               .andExpect(status().isOk())
               .andExpect(jsonPath("$.reservations[0].title").value("吾輩は猫である"));
    }

    @Test
    void cancel_自身の予約は204を返す() throws Exception {
        mockMvc.perform(delete("/api/reservations/5")
                .header("Authorization", userToken()))
               .andExpect(status().isNoContent());
        verify(reservationService).cancelReservation("user01", 5);
    }

    @Test
    void cancel_他人の予約は403を返す() throws Exception {
        doThrow(new ForbiddenOperationException("他の利用者の予約は操作できません。"))
                .when(reservationService).cancelReservation(anyString(), anyInt());

        mockMvc.perform(delete("/api/reservations/5")
                .header("Authorization", userToken()))
               .andExpect(status().isForbidden());
    }

    @Test
    void getAll_管理者は200を返す() throws Exception {
        when(reservationService.getAllReservations())
                .thenReturn(new ReservationListResponse(1, List.of(sampleItem())));

        mockMvc.perform(get("/api/reservations")
                .header("Authorization", adminToken()))
               .andExpect(status().isOk())
               .andExpect(jsonPath("$.totalCount").value(1));
    }

    @Test
    void getAll_一般ユーザーは403を返す() throws Exception {
        mockMvc.perform(get("/api/reservations")
                .header("Authorization", userToken()))
               .andExpect(status().isForbidden());
        verify(reservationService, never()).getAllReservations();
    }

    @Test
    void updateStatus_管理者は200を返す() throws Exception {
        when(reservationService.updateStatus(eq(5), eq("READY"))).thenReturn(sampleItem());

        mockMvc.perform(patch("/api/reservations/5/status")
                .header("Authorization", adminToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"status":"READY"}
                        """))
               .andExpect(status().isOk());
    }

    @Test
    void updateStatus_一般ユーザーは403を返す() throws Exception {
        mockMvc.perform(patch("/api/reservations/5/status")
                .header("Authorization", userToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"status":"READY"}
                        """))
               .andExpect(status().isForbidden());
        verify(reservationService, never()).updateStatus(anyInt(), anyString());
    }
}
