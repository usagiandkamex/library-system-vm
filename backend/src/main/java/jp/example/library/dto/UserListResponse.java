package jp.example.library.dto;

import java.util.List;

public class UserListResponse {

    private List<UserSummary> users;

    public UserListResponse(List<UserSummary> users) {
        this.users = users;
    }

    public List<UserSummary> getUsers() { return users; }

    public static class UserSummary {
        private Integer userId;
        private String username;
        private String role;

        public UserSummary(Integer userId, String username, String role) {
            this.userId = userId;
            this.username = username;
            this.role = role;
        }

        public Integer getUserId() { return userId; }
        public String getUsername() { return username; }
        public String getRole() { return role; }
    }
}
