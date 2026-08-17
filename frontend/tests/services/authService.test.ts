import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { login, logout, getRole, isAdmin, isAuthenticated } from '../../src/services/authService';

vi.mock('../../src/lib/apiClient', () => ({
  default: {
    post: vi.fn(),
  },
}));

import apiClient from '../../src/lib/apiClient';

describe('authService', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    localStorage.clear();
  });

  afterEach(() => {
    localStorage.clear();
  });

  it('login: 正常ログインで JWT と role を localStorage に保存する', async () => {
    (apiClient.post as ReturnType<typeof vi.fn>).mockResolvedValue({
      data: { token: 'mock.jwt.token', expiresAt: '2099-12-31T00:00:00Z', role: 'USER' },
    });

    const result = await login('user01', 'Password@123');

    expect(apiClient.post).toHaveBeenCalledWith('/auth/login', {
      username: 'user01',
      password: 'Password@123',
    });
    expect(localStorage.getItem('token')).toBe('mock.jwt.token');
    expect(localStorage.getItem('role')).toBe('USER');
    expect(result.token).toBe('mock.jwt.token');
  });

  it('login: 管理者ログインで isAdmin が true になる', async () => {
    (apiClient.post as ReturnType<typeof vi.fn>).mockResolvedValue({
      data: { token: 'mock.jwt.token', expiresAt: '2099-12-31T00:00:00Z', role: 'ADMIN' },
    });

    await login('admin', 'Password@123');

    expect(getRole()).toBe('ADMIN');
    expect(isAdmin()).toBe(true);
  });

  it('logout: localStorage から token と role を削除する', () => {
    localStorage.setItem('token', 'some.token');
    localStorage.setItem('role', 'USER');
    logout();
    expect(localStorage.getItem('token')).toBeNull();
    expect(localStorage.getItem('role')).toBeNull();
    expect(isAuthenticated()).toBe(false);
    expect(isAdmin()).toBe(false);
  });
});
