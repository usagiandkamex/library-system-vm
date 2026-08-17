package jp.example.library.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

public class CreateBookRequest {

    @NotBlank
    @Pattern(regexp = "^[0-9]{13}$", message = "ISBN は 13 桁の数字で入力してください")
    private String isbn;

    @NotBlank
    @Size(min = 1, max = 300)
    private String title;

    @NotBlank
    @Size(min = 1, max = 200)
    private String author;

    @NotBlank
    @Size(min = 1, max = 200)
    private String publisher;

    @NotNull
    @Min(1000)
    @Max(2100)
    private Short publishedYear;

    public CreateBookRequest() {}

    public String getIsbn() { return isbn; }
    public String getTitle() { return title; }
    public String getAuthor() { return author; }
    public String getPublisher() { return publisher; }
    public Short getPublishedYear() { return publishedYear; }

    public void setIsbn(String isbn) { this.isbn = isbn; }
    public void setTitle(String title) { this.title = title; }
    public void setAuthor(String author) { this.author = author; }
    public void setPublisher(String publisher) { this.publisher = publisher; }
    public void setPublishedYear(Short publishedYear) { this.publishedYear = publishedYear; }
}
