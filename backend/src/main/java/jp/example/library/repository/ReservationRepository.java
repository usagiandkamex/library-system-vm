package jp.example.library.repository;

import jp.example.library.model.Reservation;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;

public interface ReservationRepository extends JpaRepository<Reservation, Integer> {

    @Query("SELECT r FROM Reservation r " +
           "JOIN FETCH r.collection c " +
           "JOIN FETCH c.book " +
           "JOIN FETCH c.library " +
           "JOIN FETCH r.user " +
           "WHERE r.user.username = :username " +
           "ORDER BY r.reservedAt DESC")
    List<Reservation> findByUsernameWithDetails(@Param("username") String username);

    @Query("SELECT r FROM Reservation r " +
           "JOIN FETCH r.collection c " +
           "JOIN FETCH c.book " +
           "JOIN FETCH c.library " +
           "JOIN FETCH r.user " +
           "ORDER BY r.reservedAt DESC")
    List<Reservation> findAllWithDetails();

    boolean existsByUserUserIdAndCollectionCollectionIdAndStatusIn(
            Integer userId, Integer collectionId, List<String> statuses);
}
