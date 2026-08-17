package jp.example.library.service;

import jp.example.library.dto.ReservationListResponse;
import jp.example.library.dto.ReservationListResponse.ReservationItem;
import jp.example.library.exception.DuplicateReservationException;
import jp.example.library.exception.ForbiddenOperationException;
import jp.example.library.exception.ResourceNotFoundException;
import jp.example.library.model.Collection;
import jp.example.library.model.Reservation;
import jp.example.library.model.User;
import jp.example.library.repository.CollectionRepository;
import jp.example.library.repository.ReservationRepository;
import jp.example.library.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;

@Service
@Transactional(readOnly = true)
public class ReservationService {

    private static final List<String> ACTIVE_STATUSES = List.of("PENDING", "READY");

    private final ReservationRepository reservationRepository;
    private final CollectionRepository collectionRepository;
    private final UserRepository userRepository;

    public ReservationService(ReservationRepository reservationRepository,
                              CollectionRepository collectionRepository,
                              UserRepository userRepository) {
        this.reservationRepository = reservationRepository;
        this.collectionRepository = collectionRepository;
        this.userRepository = userRepository;
    }

    /** 予約を作成する（任意の蔵書が対象）。既にアクティブな予約がある場合は重複エラー。 */
    @Transactional
    public ReservationItem createReservation(String username, Integer collectionId) {
        User user = userRepository.findByUsername(username)
                .orElseThrow(() -> new ResourceNotFoundException("利用者が見つかりません。"));
        Collection collection = collectionRepository.findById(collectionId)
                .orElseThrow(() -> new ResourceNotFoundException("指定された蔵書が見つかりません。"));

        if (reservationRepository.existsByUserUserIdAndCollectionCollectionIdAndStatusIn(
                user.getUserId(), collectionId, ACTIVE_STATUSES)) {
            throw new DuplicateReservationException("この蔵書は既に予約済みです。");
        }

        Reservation reservation = new Reservation();
        reservation.setUser(user);
        reservation.setCollection(collection);
        reservation.setReservedAt(LocalDate.now());
        reservation.setStatus("PENDING");
        return toItem(reservationRepository.save(reservation));
    }

    /** 自身の予約をキャンセルする。他人の予約は操作できない。 */
    @Transactional
    public void cancelReservation(String username, Integer reservationId) {
        Reservation reservation = reservationRepository.findById(reservationId)
                .orElseThrow(() -> new ResourceNotFoundException("指定された予約が見つかりません。"));
        if (!reservation.getUser().getUsername().equals(username)) {
            throw new ForbiddenOperationException("他の利用者の予約は操作できません。");
        }
        reservation.setStatus("CANCELLED");
        reservation.setUpdatedAt(OffsetDateTime.now());
    }

    /** 自身の予約一覧を取得する。 */
    public ReservationListResponse getMyReservations(String username) {
        return toResponse(reservationRepository.findByUsernameWithDetails(username));
    }

    /** 全予約を取得する（管理者用）。 */
    public ReservationListResponse getAllReservations() {
        return toResponse(reservationRepository.findAllWithDetails());
    }

    /** 予約の状態を変更する（管理者用）。 */
    @Transactional
    public ReservationItem updateStatus(Integer reservationId, String status) {
        Reservation reservation = reservationRepository.findById(reservationId)
                .orElseThrow(() -> new ResourceNotFoundException("指定された予約が見つかりません。"));
        reservation.setStatus(status);
        reservation.setUpdatedAt(OffsetDateTime.now());
        return toItem(reservation);
    }

    private ReservationListResponse toResponse(List<Reservation> reservations) {
        List<ReservationItem> items = reservations.stream().map(this::toItem).toList();
        return new ReservationListResponse(items.size(), items);
    }

    private ReservationItem toItem(Reservation r) {
        return new ReservationItem(
                r.getReservationId(),
                r.getUser().getUserId(),
                r.getUser().getUsername(),
                r.getCollection().getCollectionId(),
                r.getCollection().getBook().getBookId(),
                r.getCollection().getBook().getTitle(),
                r.getCollection().getLibrary().getLibraryId(),
                r.getCollection().getLibrary().getName(),
                r.getReservedAt(),
                r.getStatus());
    }
}
