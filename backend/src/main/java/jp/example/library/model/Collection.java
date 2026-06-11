package jp.example.library.model;

import jakarta.persistence.*;
import java.time.OffsetDateTime;

@Entity
@Table(name = "collections",
       uniqueConstraints = @UniqueConstraint(columnNames = {"library_id", "book_id"}))
public class Collection {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "collection_id")
    private Integer collectionId;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "library_id", nullable = false)
    private Library library;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "book_id", nullable = false)
    private Book book;

    @Column(name = "is_available", nullable = false)
    private Boolean isAvailable = true;

    @Column(name = "updated_at", nullable = false,
            columnDefinition = "TIMESTAMP WITH TIME ZONE DEFAULT NOW()")
    private OffsetDateTime updatedAt;

    public Collection() {}

    public Integer getCollectionId() { return collectionId; }
    public Library getLibrary() { return library; }
    public Book getBook() { return book; }
    public Boolean getIsAvailable() { return isAvailable; }
    public OffsetDateTime getUpdatedAt() { return updatedAt; }

    public void setCollectionId(Integer collectionId) { this.collectionId = collectionId; }
    public void setLibrary(Library library) { this.library = library; }
    public void setBook(Book book) { this.book = book; }
    public void setIsAvailable(Boolean isAvailable) { this.isAvailable = isAvailable; }
    public void setUpdatedAt(OffsetDateTime updatedAt) { this.updatedAt = updatedAt; }
}
