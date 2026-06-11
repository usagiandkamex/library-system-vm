package jp.example.library.dto;

import java.util.List;

public class BookSearchResponse {

    private int totalCount;
    private List<BookSummary> books;

    public BookSearchResponse(int totalCount, List<BookSummary> books) {
        this.totalCount = totalCount;
        this.books = books;
    }

    public int getTotalCount() { return totalCount; }
    public List<BookSummary> getBooks() { return books; }

    public static class BookSummary {
        private Integer bookId;
        private String title;
        private String author;
        private String publisher;
        private Short publishedYear;
        private List<LibrarySummary> libraries;

        public BookSummary(Integer bookId, String title, String author,
                           String publisher, Short publishedYear,
                           List<LibrarySummary> libraries) {
            this.bookId = bookId;
            this.title = title;
            this.author = author;
            this.publisher = publisher;
            this.publishedYear = publishedYear;
            this.libraries = libraries;
        }

        public Integer getBookId() { return bookId; }
        public String getTitle() { return title; }
        public String getAuthor() { return author; }
        public String getPublisher() { return publisher; }
        public Short getPublishedYear() { return publishedYear; }
        public List<LibrarySummary> getLibraries() { return libraries; }
    }

    public static class LibrarySummary {
        private Integer libraryId;
        private String libraryName;
        private boolean isAvailable;

        public LibrarySummary(Integer libraryId, String libraryName, boolean isAvailable) {
            this.libraryId = libraryId;
            this.libraryName = libraryName;
            this.isAvailable = isAvailable;
        }

        public Integer getLibraryId() { return libraryId; }
        public String getLibraryName() { return libraryName; }
        public boolean isAvailable() { return isAvailable; }
    }
}
