import { useState } from 'react';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import TextField from '@mui/material/TextField';
import Button from '@mui/material/Button';
import Alert from '@mui/material/Alert';
import Stack from '@mui/material/Stack';
import axios from 'axios';
import { createBook } from '../services/bookService';
import type { CreateBookRequest } from '../types';

const EMPTY: CreateBookRequest = {
  isbn: '',
  title: '',
  author: '',
  publisher: '',
  publishedYear: new Date().getFullYear(),
};

export function AddBookPage() {
  const [form, setForm] = useState<CreateBookRequest>(EMPTY);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [success, setSuccess] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const handleChange =
    (field: keyof CreateBookRequest) =>
    (e: React.ChangeEvent<HTMLInputElement>) => {
      const value = field === 'publishedYear' ? Number(e.target.value) : e.target.value;
      setForm((prev) => ({ ...prev, [field]: value }));
    };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setIsSubmitting(true);
    setSuccess(null);
    setError(null);
    try {
      const created = await createBook(form);
      setSuccess(`「${created.title}」を登録しました。`);
      setForm(EMPTY);
    } catch (err) {
      if (axios.isAxiosError(err) && err.response?.status === 409) {
        setError('指定された ISBN の書籍は既に登録されています。');
      } else if (axios.isAxiosError(err) && err.response?.status === 400) {
        setError('入力内容に誤りがあります。各項目を確認してください。');
      } else {
        setError('書籍の登録に失敗しました。');
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <Box>
      <Typography variant="h4" component="h1" gutterBottom>
        蔵書追加
      </Typography>
      {success && <Alert severity="success" sx={{ mb: 2 }}>{success}</Alert>}
      {error && <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert>}
      <Box component="form" onSubmit={handleSubmit} sx={{ maxWidth: 480 }}>
        <Stack spacing={2}>
          <TextField
            label="ISBN（13桁の数字）"
            value={form.isbn}
            onChange={handleChange('isbn')}
            required
            inputProps={{ pattern: '[0-9]{13}', maxLength: 13 }}
          />
          <TextField label="タイトル" value={form.title} onChange={handleChange('title')} required />
          <TextField label="著者" value={form.author} onChange={handleChange('author')} required />
          <TextField label="出版社" value={form.publisher} onChange={handleChange('publisher')} required />
          <TextField
            label="出版年"
            type="number"
            value={form.publishedYear}
            onChange={handleChange('publishedYear')}
            required
            inputProps={{ min: 1000, max: 2100 }}
          />
          <Button type="submit" variant="contained" disabled={isSubmitting}>
            {isSubmitting ? '登録中...' : '登録する'}
          </Button>
        </Stack>
      </Box>
    </Box>
  );
}
