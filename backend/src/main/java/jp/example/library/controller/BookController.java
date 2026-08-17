package jp.example.library.controller;

import jakarta.validation.Valid;
import jp.example.library.dto.BookDetailResponse;
import jp.example.library.dto.BookResponse;
import jp.example.library.dto.BookSearchResponse;
import jp.example.library.dto.CreateBookRequest;
import jp.example.library.service.BookService;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/books")
public class BookController {

    private final BookService bookService;

    public BookController(BookService bookService) {
        this.bookService = bookService;
    }

    /**
     * 書籍キーワード検索
     * GET /api/books/search?q=キーワード
     */
    @GetMapping("/search")
    public ResponseEntity<BookSearchResponse> searchBooks(
            @RequestParam(name = "q", required = false) String q) {

        if (q == null || q.isBlank()) {
            return ResponseEntity.badRequest().build();
        }
        return ResponseEntity.ok(bookService.searchBooks(q.trim()));
    }

    /**
     * 書籍詳細取得
     * GET /api/books/{bookId}
     */
    @GetMapping("/{bookId}")
    public ResponseEntity<BookDetailResponse> getBookDetail(@PathVariable Integer bookId) {
        return bookService.getBookDetail(bookId)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    /**
     * 蔵書追加（管理者のみ）
     * POST /api/books
     */
    @PostMapping
    public ResponseEntity<BookResponse> createBook(@Valid @RequestBody CreateBookRequest request) {
        BookResponse created = bookService.addBook(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }
}
