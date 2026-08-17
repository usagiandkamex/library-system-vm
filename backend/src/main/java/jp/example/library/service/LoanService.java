package jp.example.library.service;

import jp.example.library.dto.LoanListResponse;
import jp.example.library.dto.LoanListResponse.LoanItem;
import jp.example.library.dto.UserListResponse;
import jp.example.library.dto.UserListResponse.UserSummary;
import jp.example.library.exception.ResourceNotFoundException;
import jp.example.library.model.Loan;
import jp.example.library.repository.LoanRepository;
import jp.example.library.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@Transactional(readOnly = true)
public class LoanService {

    private final LoanRepository loanRepository;
    private final UserRepository userRepository;

    public LoanService(LoanRepository loanRepository, UserRepository userRepository) {
        this.loanRepository = loanRepository;
        this.userRepository = userRepository;
    }

    /** 認証中の利用者自身の貸出履歴を取得する */
    public LoanListResponse getMyLoans(String username) {
        return toResponse(loanRepository.findByUsernameWithDetails(username));
    }

    /** 指定利用者の貸出履歴を取得する（管理者用） */
    public LoanListResponse getUserLoans(Integer userId) {
        if (!userRepository.existsById(userId)) {
            throw new ResourceNotFoundException("指定された利用者が見つかりません。");
        }
        return toResponse(loanRepository.findByUserIdWithDetails(userId));
    }

    /** 履歴閲覧対象の利用者一覧を取得する（管理者用） */
    public UserListResponse getUsers() {
        List<UserSummary> users = userRepository.findAll().stream()
                .map(u -> new UserSummary(u.getUserId(), u.getUsername(), u.getRole()))
                .toList();
        return new UserListResponse(users);
    }

    private LoanListResponse toResponse(List<Loan> loans) {
        List<LoanItem> items = loans.stream()
                .map(l -> new LoanItem(
                        l.getLoanId(),
                        l.getCollection().getBook().getBookId(),
                        l.getCollection().getBook().getTitle(),
                        l.getCollection().getLibrary().getLibraryId(),
                        l.getCollection().getLibrary().getName(),
                        l.getBorrowedAt(),
                        l.getDueDate(),
                        l.getReturnedAt(),
                        l.getStatus()))
                .toList();
        return new LoanListResponse(items.size(), items);
    }
}
