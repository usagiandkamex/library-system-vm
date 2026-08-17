package jp.example.library.repository;

import jp.example.library.model.Loan;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;

public interface LoanRepository extends JpaRepository<Loan, Integer> {

    /**
     * 指定利用者の貸出履歴を、蔵書・書籍・図書館情報を JOIN して取得する
     */
    @Query("SELECT l FROM Loan l " +
           "JOIN FETCH l.collection c " +
           "JOIN FETCH c.book " +
           "JOIN FETCH c.library " +
           "WHERE l.user.userId = :userId " +
           "ORDER BY l.borrowedAt DESC")
    List<Loan> findByUserIdWithDetails(@Param("userId") Integer userId);

    /**
     * 認証中の利用者名から貸出履歴を取得する
     */
    @Query("SELECT l FROM Loan l " +
           "JOIN FETCH l.collection c " +
           "JOIN FETCH c.book " +
           "JOIN FETCH c.library " +
           "WHERE l.user.username = :username " +
           "ORDER BY l.borrowedAt DESC")
    List<Loan> findByUsernameWithDetails(@Param("username") String username);
}
