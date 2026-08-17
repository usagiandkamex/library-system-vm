package jp.example.library.dto;

public class BookResponse {

    private Integer bookId;
    private String isbn;
    private String title;
    private String author;
    private String publisher;
    private Short publishedYear;

    public BookResponse(Integer bookId, String isbn, String title, String author,
                        String publisher, Short publishedYear) {
        this.bookId = bookId;
        this.isbn = isbn;
        this.title = title;
        this.author = author;
        this.publisher = publisher;
        this.publishedYear = publishedYear;
    }

    public Integer getBookId() { return bookId; }
    public String getIsbn() { return isbn; }
    public String getTitle() { return title; }
    public String getAuthor() { return author; }
    public String getPublisher() { return publisher; }
    public Short getPublishedYear() { return publishedYear; }
}
