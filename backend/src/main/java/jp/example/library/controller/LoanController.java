package jp.example.library.controller;

import jp.example.library.dto.LoanListResponse;
import jp.example.library.dto.UserListResponse;
import jp.example.library.service.LoanService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/loans")
public class LoanController {

    private final LoanService loanService;

    public LoanController(LoanService loanService) {
        this.loanService = loanService;
    }

    /** 自身の貸出履歴取得 GET /api/loans/me */
    @GetMapping("/me")
    public ResponseEntity<LoanListResponse> getMyLoans(Authentication authentication) {
        return ResponseEntity.ok(loanService.getMyLoans(authentication.getName()));
    }

    /** 利用者一覧取得（管理者）GET /api/loans/users */
    @GetMapping("/users")
    public ResponseEntity<UserListResponse> getUsers() {
        return ResponseEntity.ok(loanService.getUsers());
    }

    /** 指定利用者の貸出履歴取得（管理者）GET /api/loans/users/{userId} */
    @GetMapping("/users/{userId}")
    public ResponseEntity<LoanListResponse> getUserLoans(@PathVariable Integer userId) {
        return ResponseEntity.ok(loanService.getUserLoans(userId));
    }
}
