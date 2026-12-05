import { useInfiniteQuery, useQuery } from '@tanstack/react-query'
import { ApiError, apiFetch } from './client'
import type { InstrumentPage, UserSummary } from './instruments'
import type { Progress } from './progress'

export type UserHome = UserSummary & {
  progress: Progress
}

// 他のユーザーのホーム（閲覧のみ）。見られない・存在しないユーザー（404）は null
export function useUserHome(id: number) {
  return useQuery({
    queryKey: ['user', id],
    queryFn: async (): Promise<UserHome | null> => {
      try {
        return await apiFetch<UserHome>(`/api/users/${id}`)
      } catch (error) {
        if (error instanceof ApiError && error.status === 404) return null
        throw error
      }
    },
    enabled: Number.isInteger(id) && id > 0,
  })
}

// その人の習得済みの器具。30件ずつ続きを読み込む（無限スクロール）
export function useUserLearnedInstruments(id: number, enabled: boolean) {
  return useInfiniteQuery({
    queryKey: ['user', id, 'learned_instruments'],
    queryFn: ({ pageParam }) =>
      apiFetch<InstrumentPage>(
        `/api/users/${id}/learned_instruments${pageParam === null ? '' : `?after=${pageParam}`}`,
      ),
    initialPageParam: null as number | null,
    getNextPageParam: (lastPage) => lastPage.next_cursor,
    enabled,
  })
}
