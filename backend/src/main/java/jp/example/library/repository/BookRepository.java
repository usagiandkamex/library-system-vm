package jp.example.library.repository;

import jp.example.library.model.Book;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;

public interface BookRepository extends JpaRepository<Book, Integer> {

    /**
     * タイトルまたは著者名でキーワード部分一致検索（大文字小文字を区別しない）
     */
    @Query("SELECT DISTINCT b FROM Book b " +
           "WHERE LOWER(b.title) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
           "   OR LOWER(b.author) LIKE LOWER(CONCAT('%', :keyword, '%')) " +
           "ORDER BY b.bookId ASC")
    List<Book> searchByKeyword(@Param("keyword") String keyword);

    boolean existsByIsbn(String isbn);
}
