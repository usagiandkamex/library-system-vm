import { useState } from 'react';

interface Props {
  onLogin: (username: string, password: string) => void;
  isLoading: boolean;
  error: string | null;
}

export function LoginForm({ onLogin, isLoading, error }: Props) {
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (username && password) {
      onLogin(username, password);
    }
  };

  return (
    <form onSubmit={handleSubmit} style={{ maxWidth: 400, margin: '0 auto' }}>
      <div style={{ marginBottom: '16px' }}>
        <label htmlFor="username" style={{ display: 'block', marginBottom: '4px' }}>
          ユーザー名
        </label>
        <input
          id="username"
          type="text"
          value={username}
          onChange={(e) => setUsername(e.target.value)}
          style={{ width: '100%', padding: '8px', boxSizing: 'border-box' }}
          autoComplete="username"
        />
      </div>
      <div style={{ marginBottom: '16px' }}>
        <label htmlFor="password" style={{ display: 'block', marginBottom: '4px' }}>
          パスワード
        </label>
        <input
          id="password"
          type="password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          style={{ width: '100%', padding: '8px', boxSizing: 'border-box' }}
          autoComplete="current-password"
        />
      </div>
      {error && (
        <p role="alert" style={{ color: '#721c24', marginBottom: '12px' }}>
          {error}
        </p>
      )}
      <button
        type="submit"
        disabled={isLoading || !username || !password}
        style={{ width: '100%', padding: '10px', fontSize: '16px' }}
      >
        {isLoading ? 'ログイン中...' : 'ログイン'}
      </button>
    </form>
  );
}
