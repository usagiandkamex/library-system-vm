package jp.example.library.dto;

import java.time.LocalDate;
import java.util.List;

public class LoanListResponse {

    private int totalCount;
    private List<LoanItem> loans;

    public LoanListResponse(int totalCount, List<LoanItem> loans) {
        this.totalCount = totalCount;
        this.loans = loans;
    }

    public int getTotalCount() { return totalCount; }
    public List<LoanItem> getLoans() { return loans; }

    public static class LoanItem {
        private Integer loanId;
        private Integer bookId;
        private String title;
        private Integer libraryId;
        private String libraryName;
        private LocalDate borrowedAt;
        private LocalDate dueDate;
        private LocalDate returnedAt;
        private String status;

        public LoanItem(Integer loanId, Integer bookId, String title,
                        Integer libraryId, String libraryName,
                        LocalDate borrowedAt, LocalDate dueDate,
                        LocalDate returnedAt, String status) {
            this.loanId = loanId;
            this.bookId = bookId;
            this.title = title;
            this.libraryId = libraryId;
            this.libraryName = libraryName;
            this.borrowedAt = borrowedAt;
            this.dueDate = dueDate;
            this.returnedAt = returnedAt;
            this.status = status;
        }

        public Integer getLoanId() { return loanId; }
        public Integer getBookId() { return bookId; }
        public String getTitle() { return title; }
        public Integer getLibraryId() { return libraryId; }
        public String getLibraryName() { return libraryName; }
        public LocalDate getBorrowedAt() { return borrowedAt; }
        public LocalDate getDueDate() { return dueDate; }
        public LocalDate getReturnedAt() { return returnedAt; }
        public String getStatus() { return status; }
    }
}
