package jp.example.library.model;

import jakarta.persistence.*;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "books")
public class Book {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "book_id")
    private Integer bookId;

    @Column(name = "isbn", nullable = false, unique = true, length = 13)
    private String isbn;

    @Column(name = "title", nullable = false, length = 300)
    private String title;

    @Column(name = "author", nullable = false, length = 200)
    private String author;

    @Column(name = "publisher", nullable = false, length = 200)
    private String publisher;

    @Column(name = "published_year", nullable = false)
    private Short publishedYear;

    @Column(name = "created_at", nullable = false, updatable = false,
            columnDefinition = "TIMESTAMP WITH TIME ZONE DEFAULT NOW()")
    private OffsetDateTime createdAt;

    @OneToMany(mappedBy = "book", fetch = FetchType.LAZY)
    private List<Collection> collections = new ArrayList<>();

    public Book() {}

    public Integer getBookId() { return bookId; }
    public String getIsbn() { return isbn; }
    public String getTitle() { return title; }
    public String getAuthor() { return author; }
    public String getPublisher() { return publisher; }
    public Short getPublishedYear() { return publishedYear; }
    public OffsetDateTime getCreatedAt() { return createdAt; }
    public List<Collection> getCollections() { return collections; }

    public void setBookId(Integer bookId) { this.bookId = bookId; }
    public void setIsbn(String isbn) { this.isbn = isbn; }
    public void setTitle(String title) { this.title = title; }
    public void setAuthor(String author) { this.author = author; }
    public void setPublisher(String publisher) { this.publisher = publisher; }
    public void setPublishedYear(Short publishedYear) { this.publishedYear = publishedYear; }
    public void setCreatedAt(OffsetDateTime createdAt) { this.createdAt = createdAt; }
}
