import type { ReservationStatus } from '../types';

export const RESERVATION_STATUS: Record<
  ReservationStatus,
  { label: string; color: 'warning' | 'info' | 'default' | 'success' }
> = {
  PENDING: { label: '予約中', color: 'warning' },
  READY: { label: '貸出準備完了', color: 'info' },
  CANCELLED: { label: 'キャンセル済', color: 'default' },
  COMPLETED: { label: '完了', color: 'success' },
};

export const RESERVATION_STATUS_ORDER: ReservationStatus[] = [
  'PENDING',
  'READY',
  'CANCELLED',
  'COMPLETED',
];
