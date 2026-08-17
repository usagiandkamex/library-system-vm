import apiClient from '../lib/apiClient';
import type { LoanListResponse, UserListResponse } from '../types';

export async function getMyLoans(): Promise<LoanListResponse> {
  const response = await apiClient.get<LoanListResponse>('/loans/me');
  return response.data;
}

export async function getUsers(): Promise<UserListResponse> {
  const response = await apiClient.get<UserListResponse>('/loans/users');
  return response.data;
}

export async function getUserLoans(userId: number): Promise<LoanListResponse> {
  const response = await apiClient.get<LoanListResponse>(`/loans/users/${userId}`);
  return response.data;
}
