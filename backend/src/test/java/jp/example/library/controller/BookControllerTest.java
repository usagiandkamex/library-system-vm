package jp.example.library.controller;

import jp.example.library.config.GlobalExceptionHandler;
import jp.example.library.config.SecurityConfig;
import jp.example.library.dto.BookDetailResponse;
import jp.example.library.dto.BookResponse;
import jp.example.library.dto.BookSearchResponse;
import jp.example.library.exception.DuplicateIsbnException;
import jp.example.library.security.JwtAuthFilter;
import jp.example.library.security.JwtUtil;
import jp.example.library.service.BookService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(BookController.class)
@Import({SecurityConfig.class, JwtAuthFilter.class, JwtUtil.class, GlobalExceptionHandler.class})
@TestPropertySource(properties = {
    "app.jwt.signing-key=test-secret-key-at-least-32-characters-long",
    "app.jwt.expiration-ms=3600000"
})
class BookControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private BookService bookService;

    @Autowired
    private JwtUtil jwtUtil;

    private String bearerToken() {
        return "Bearer " + jwtUtil.generateToken("testuser", "USER");
    }

    private String adminToken() {
        return "Bearer " + jwtUtil.generateToken("admin", "ADMIN");
    }

    private static final String VALID_BOOK_JSON = """
            {"isbn":"9784000000101","title":"新しい本","author":"著者名","publisher":"出版社名","publishedYear":2026}
            """;

    @Test
    void searchBooks_認証なしは401を返す() throws Exception {
        mockMvc.perform(get("/api/books/search").param("q", "猫"))
               .andExpect(status().isUnauthorized());
    }

    @Test
    void searchBooks_空クエリは400を返す() throws Exception {
        mockMvc.perform(get("/api/books/search")
                .header("Authorization", bearerToken()))
               .andExpect(status().isBadRequest());
    }

    @Test
    void getBookDetail_認証なしは401を返す() throws Exception {
        mockMvc.perform(get("/api/books/1"))
               .andExpect(status().isUnauthorized());
    }

    @Test
    void getBookDetail_存在しないIDは404を返す() throws Exception {
        when(bookService.getBookDetail(999)).thenReturn(Optional.empty());

        mockMvc.perform(get("/api/books/999")
                .header("Authorization", bearerToken()))
               .andExpect(status().isNotFound());
    }

    @Test
    void createBook_管理者は201を返す() throws Exception {
        when(bookService.addBook(any())).thenReturn(
                new BookResponse(101, "9784000000101", "新しい本", "著者名", "出版社名", (short) 2026));

        mockMvc.perform(post("/api/books")
                .header("Authorization", adminToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content(VALID_BOOK_JSON))
               .andExpect(status().isCreated())
               .andExpect(jsonPath("$.bookId").value(101));
    }

    @Test
    void createBook_一般ユーザーは403を返す() throws Exception {
        mockMvc.perform(post("/api/books")
                .header("Authorization", bearerToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content(VALID_BOOK_JSON))
               .andExpect(status().isForbidden());
        verify(bookService, never()).addBook(any());
    }

    @Test
    void createBook_認証なしは401を返す() throws Exception {
        mockMvc.perform(post("/api/books")
                .contentType(MediaType.APPLICATION_JSON)
                .content(VALID_BOOK_JSON))
               .andExpect(status().isUnauthorized());
    }

    @Test
    void createBook_ISBN重複は409を返す() throws Exception {
        when(bookService.addBook(any()))
                .thenThrow(new DuplicateIsbnException("指定された ISBN の書籍は既に登録されています。"));

        mockMvc.perform(post("/api/books")
                .header("Authorization", adminToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content(VALID_BOOK_JSON))
               .andExpect(status().isConflict());
    }

    @Test
    void createBook_入力不正は400を返す() throws Exception {
        mockMvc.perform(post("/api/books")
                .header("Authorization", adminToken())
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"isbn":"invalid","title":"","author":"","publisher":"","publishedYear":0}
                        """))
               .andExpect(status().isBadRequest());
    }
}
