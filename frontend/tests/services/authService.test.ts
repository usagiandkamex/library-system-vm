import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { login, logout } from '../../src/services/authService';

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

  it('login: 正常ログインで JWT を localStorage に保存する', async () => {
    (apiClient.post as ReturnType<typeof vi.fn>).mockResolvedValue({
      data: { token: 'mock.jwt.token', expiresAt: '2099-12-31T00:00:00Z' },
    });

    const result = await login('user01', 'Password@123');

    expect(apiClient.post).toHaveBeenCalledWith('/auth/login', {
      username: 'user01',
      password: 'Password@123',
    });
    expect(localStorage.getItem('token')).toBe('mock.jwt.token');
    expect(result.token).toBe('mock.jwt.token');
  });

  it('logout: localStorage から token を削除する', () => {
    localStorage.setItem('token', 'some.token');
    logout();
    expect(localStorage.getItem('token')).toBeNull();
  });
});
