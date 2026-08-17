import apiClient from '../lib/apiClient';
import type { LoginResponse, Role } from '../types';

export async function login(username: string, password: string): Promise<LoginResponse> {
  const response = await apiClient.post<LoginResponse>('/auth/login', { username, password });
  localStorage.setItem('token', response.data.token);
  localStorage.setItem('role', response.data.role);
  return response.data;
}

export function logout(): void {
  localStorage.removeItem('token');
  localStorage.removeItem('role');
}

export function getToken(): string | null {
  return localStorage.getItem('token');
}

export function getRole(): Role | null {
  return localStorage.getItem('role') as Role | null;
}

export function isAuthenticated(): boolean {
  return getToken() !== null;
}

export function isAdmin(): boolean {
  return getRole() === 'ADMIN';
}
