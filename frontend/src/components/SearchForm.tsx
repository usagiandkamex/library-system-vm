import { useState } from 'react';

interface Props {
  onSearch: (keyword: string) => void;
  isLoading: boolean;
}

export function SearchForm({ onSearch, isLoading }: Props) {
  const [keyword, setKeyword] = useState('');

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (keyword.trim()) {
      onSearch(keyword.trim());
    }
  };

  return (
    <form onSubmit={handleSubmit} style={{ display: 'flex', gap: '8px', marginBottom: '16px' }}>
      <input
        type="text"
        value={keyword}
        onChange={(e) => setKeyword(e.target.value)}
        placeholder="キーワードを入力（タイトル・著者名）"
        style={{ flex: 1, padding: '8px', fontSize: '16px' }}
      />
      <button type="submit" disabled={isLoading || !keyword.trim()}>
        {isLoading ? '検索中...' : '検索'}
      </button>
    </form>
  );
}
