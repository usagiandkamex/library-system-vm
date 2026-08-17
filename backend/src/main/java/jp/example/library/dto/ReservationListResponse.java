package jp.example.library.dto;

import java.time.LocalDate;
import java.util.List;

public class ReservationListResponse {

    private int totalCount;
    private List<ReservationItem> reservations;

    public ReservationListResponse(int totalCount, List<ReservationItem> reservations) {
        this.totalCount = totalCount;
        this.reservations = reservations;
    }

    public int getTotalCount() { return totalCount; }
    public List<ReservationItem> getReservations() { return reservations; }

    public static class ReservationItem {
        private Integer reservationId;
        private Integer userId;
        private String username;
        private Integer collectionId;
        private Integer bookId;
        private String title;
        private Integer libraryId;
        private String libraryName;
        private LocalDate reservedAt;
        private String status;

        public ReservationItem(Integer reservationId, Integer userId, String username,
                               Integer collectionId, Integer bookId, String title,
                               Integer libraryId, String libraryName,
                               LocalDate reservedAt, String status) {
            this.reservationId = reservationId;
            this.userId = userId;
            this.username = username;
            this.collectionId = collectionId;
            this.bookId = bookId;
            this.title = title;
            this.libraryId = libraryId;
            this.libraryName = libraryName;
            this.reservedAt = reservedAt;
            this.status = status;
        }

        public Integer getReservationId() { return reservationId; }
        public Integer getUserId() { return userId; }
        public String getUsername() { return username; }
        public Integer getCollectionId() { return collectionId; }
        public Integer getBookId() { return bookId; }
        public String getTitle() { return title; }
        public Integer getLibraryId() { return libraryId; }
        public String getLibraryName() { return libraryName; }
        public LocalDate getReservedAt() { return reservedAt; }
        public String getStatus() { return status; }
    }
}
