package jp.example.library.dto;

import java.util.List;

public class BookDetailResponse {

    private Integer bookId;
    private String isbn;
    private String title;
    private String author;
    private String publisher;
    private Short publishedYear;
    private List<CollectionInfo> collections;

    public BookDetailResponse(Integer bookId, String isbn, String title, String author,
                              String publisher, Short publishedYear,
                              List<CollectionInfo> collections) {
        this.bookId = bookId;
        this.isbn = isbn;
        this.title = title;
        this.author = author;
        this.publisher = publisher;
        this.publishedYear = publishedYear;
        this.collections = collections;
    }

    public Integer getBookId() { return bookId; }
    public String getIsbn() { return isbn; }
    public String getTitle() { return title; }
    public String getAuthor() { return author; }
    public String getPublisher() { return publisher; }
    public Short getPublishedYear() { return publishedYear; }
    public List<CollectionInfo> getCollections() { return collections; }

    public static class CollectionInfo {
        private Integer collectionId;
        private Integer libraryId;
        private String libraryName;
        private String libraryAddress;
        private boolean isAvailable;

        public CollectionInfo(Integer collectionId, Integer libraryId, String libraryName,
                              String libraryAddress, boolean isAvailable) {
            this.collectionId = collectionId;
            this.libraryId = libraryId;
            this.libraryName = libraryName;
            this.libraryAddress = libraryAddress;
            this.isAvailable = isAvailable;
        }

        public Integer getCollectionId() { return collectionId; }
        public Integer getLibraryId() { return libraryId; }
        public String getLibraryName() { return libraryName; }
        public String getLibraryAddress() { return libraryAddress; }
        public boolean isAvailable() { return isAvailable; }
    }
}
