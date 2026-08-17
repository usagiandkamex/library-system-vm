package jp.example.library.controller;

import jakarta.validation.Valid;
import jp.example.library.dto.CreateReservationRequest;
import jp.example.library.dto.ReservationListResponse;
import jp.example.library.dto.ReservationListResponse.ReservationItem;
import jp.example.library.dto.UpdateReservationStatusRequest;
import jp.example.library.service.ReservationService;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/reservations")
public class ReservationController {

    private final ReservationService reservationService;

    public ReservationController(ReservationService reservationService) {
        this.reservationService = reservationService;
    }

    /** 予約作成 POST /api/reservations */
    @PostMapping
    public ResponseEntity<ReservationItem> create(
            @Valid @RequestBody CreateReservationRequest request,
            Authentication authentication) {
        ReservationItem created =
                reservationService.createReservation(authentication.getName(), request.getCollectionId());
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    /** 自身の予約一覧 GET /api/reservations/me */
    @GetMapping("/me")
    public ResponseEntity<ReservationListResponse> getMyReservations(Authentication authentication) {
        return ResponseEntity.ok(reservationService.getMyReservations(authentication.getName()));
    }

    /** 自身の予約をキャンセル DELETE /api/reservations/{reservationId} */
    @DeleteMapping("/{reservationId}")
    public ResponseEntity<Void> cancel(
            @PathVariable Integer reservationId, Authentication authentication) {
        reservationService.cancelReservation(authentication.getName(), reservationId);
        return ResponseEntity.noContent().build();
    }

    /** 全予約一覧（管理者）GET /api/reservations */
    @GetMapping
    public ResponseEntity<ReservationListResponse> getAll() {
        return ResponseEntity.ok(reservationService.getAllReservations());
    }

    /** 予約の状態変更（管理者）PATCH /api/reservations/{reservationId}/status */
    @PatchMapping("/{reservationId}/status")
    public ResponseEntity<ReservationItem> updateStatus(
            @PathVariable Integer reservationId,
            @Valid @RequestBody UpdateReservationStatusRequest request) {
        return ResponseEntity.ok(reservationService.updateStatus(reservationId, request.getStatus()));
    }
}
