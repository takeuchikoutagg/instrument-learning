import { useQuery } from '@tanstack/react-query'
import { apiFetch } from './client'

export type ProgressCount = {
  total: number
  learned: number
  rate: number
}

export type DepartmentProgress = ProgressCount & {
  id: number
  name: string
}

export type Progress = {
  overall: ProgressCount
  departments: DepartmentProgress[]
}

export const progressQueryKey = ['progress'] as const

// ログイン中の自分の進捗（全体と診療科ごと）。共通器具の数え方はサーバー側で行う
export function useProgress() {
  return useQuery({
    queryKey: progressQueryKey,
    queryFn: () => apiFetch<Progress>('/api/progress'),
  })
}
