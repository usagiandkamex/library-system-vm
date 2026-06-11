import apiClient from '../lib/apiClient';
import type { BookSearchResponse, BookDetailResponse } from '../types';

export async function searchBooks(keyword: string): Promise<BookSearchResponse> {
  const response = await apiClient.get<BookSearchResponse>('/books/search', {
    params: { q: keyword },
  });
  return response.data;
}

export async function getBookDetail(bookId: number): Promise<BookDetailResponse> {
  const response = await apiClient.get<BookDetailResponse>(`/books/${bookId}`);
  return response.data;
}
