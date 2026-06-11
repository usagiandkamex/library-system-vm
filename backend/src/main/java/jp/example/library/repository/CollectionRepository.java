package jp.example.library.repository;

import jp.example.library.model.Collection;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;

public interface CollectionRepository extends JpaRepository<Collection, Integer> {

    /**
     * 指定書籍の全蔵書情報（図書館情報を JOIN）を取得する
     */
    @Query("SELECT c FROM Collection c " +
           "JOIN FETCH c.library " +
           "WHERE c.book.bookId = :bookId " +
           "ORDER BY c.library.libraryId ASC")
    List<Collection> findByBookIdWithLibrary(@Param("bookId") Integer bookId);
}
