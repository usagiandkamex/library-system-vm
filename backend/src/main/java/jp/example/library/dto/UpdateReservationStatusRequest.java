package jp.example.library.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public class UpdateReservationStatusRequest {

    @NotBlank
    @Pattern(regexp = "PENDING|READY|CANCELLED|COMPLETED",
             message = "status は PENDING/READY/CANCELLED/COMPLETED のいずれかを指定してください")
    private String status;

    public UpdateReservationStatusRequest() {}

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
}
