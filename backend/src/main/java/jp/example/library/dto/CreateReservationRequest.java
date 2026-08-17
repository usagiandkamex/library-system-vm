package jp.example.library.dto;

import jakarta.validation.constraints.NotNull;

public class CreateReservationRequest {

    @NotNull
    private Integer collectionId;

    public CreateReservationRequest() {}

    public Integer getCollectionId() { return collectionId; }
    public void setCollectionId(Integer collectionId) { this.collectionId = collectionId; }
}
