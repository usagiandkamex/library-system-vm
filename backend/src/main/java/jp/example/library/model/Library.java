package jp.example.library.model;

import jakarta.persistence.*;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "libraries")
public class Library {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "library_id")
    private Integer libraryId;

    @Column(name = "name", nullable = false, unique = true, length = 100)
    private String name;

    @Column(name = "address", nullable = false, length = 200)
    private String address;

    @Column(name = "created_at", nullable = false, updatable = false,
            columnDefinition = "TIMESTAMP WITH TIME ZONE DEFAULT NOW()")
    private OffsetDateTime createdAt;

    @OneToMany(mappedBy = "library", fetch = FetchType.LAZY)
    private List<Collection> collections = new ArrayList<>();

    public Library() {}

    public Integer getLibraryId() { return libraryId; }
    public String getName() { return name; }
    public String getAddress() { return address; }
    public OffsetDateTime getCreatedAt() { return createdAt; }
    public List<Collection> getCollections() { return collections; }

    public void setLibraryId(Integer libraryId) { this.libraryId = libraryId; }
    public void setName(String name) { this.name = name; }
    public void setAddress(String address) { this.address = address; }
    public void setCreatedAt(OffsetDateTime createdAt) { this.createdAt = createdAt; }
}
