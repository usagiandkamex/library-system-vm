import apiClient from '../lib/apiClient';
import type { ReservationItem, ReservationListResponse, ReservationStatus } from '../types';

export async function createReservation(collectionId: number): Promise<ReservationItem> {
  const response = await apiClient.post<ReservationItem>('/reservations', { collectionId });
  return response.data;
}

export async function getMyReservations(): Promise<ReservationListResponse> {
  const response = await apiClient.get<ReservationListResponse>('/reservations/me');
  return response.data;
}

export async function cancelReservation(reservationId: number): Promise<void> {
  await apiClient.delete(`/reservations/${reservationId}`);
}

export async function getAllReservations(): Promise<ReservationListResponse> {
  const response = await apiClient.get<ReservationListResponse>('/reservations');
  return response.data;
}

export async function updateReservationStatus(
  reservationId: number,
  status: ReservationStatus
): Promise<ReservationItem> {
  const response = await apiClient.patch<ReservationItem>(
    `/reservations/${reservationId}/status`,
    { status }
  );
  return response.data;
}
