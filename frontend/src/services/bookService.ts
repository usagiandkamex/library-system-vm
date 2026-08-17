import apiClient from '../lib/apiClient';
import type { BookSearchResponse, BookDetailResponse, CreateBookRequest, BookResponse } from '../types';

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

export async function createBook(book: CreateBookRequest): Promise<BookResponse> {
  const response = await apiClient.post<BookResponse>('/books', book);
  return response.data;
}
