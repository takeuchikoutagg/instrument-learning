import { keepPreviousData, useInfiniteQuery } from '@tanstack/react-query'
import type { ListFilters } from '../features/listFilters'
import { apiFetch } from './client'

export type DepartmentRef = { id: number; name: string }

export type InstrumentCard = {
  id: number
  name: string
  image_url: string | null
  departments: DepartmentRef[]
  learned: boolean
}

export type InstrumentPage = {
  instruments: InstrumentCard[]
  total: number
  next_cursor: number | null
}

export function instrumentsUrl({ q, status, departmentIds }: ListFilters, after: number | null): string {
  const params = new URLSearchParams()
  if (q.trim()) params.set('q', q.trim())
  if (status !== 'all') params.set('status', status)
  departmentIds.forEach((id) => params.append('department_ids[]', String(id)))
  if (after !== null) params.set('after', String(after))
  const query = params.toString()
  return `/api/instruments${query ? `?${query}` : ''}`
}

// 器具一覧。30件ずつ、続きを読み込む（無限スクロール）
export function useInstruments(filters: ListFilters) {
  return useInfiniteQuery({
    queryKey: ['instruments', filters],
    queryFn: ({ pageParam }) => apiFetch<InstrumentPage>(instrumentsUrl(filters, pageParam)),
    initialPageParam: null as number | null,
    getNextPageParam: (lastPage) => lastPage.next_cursor,
    // 条件を変えたとき、新しい結果が届くまで前の結果を表示しておく（画面がちらつかないように）
    placeholderData: keepPreviousData,
  })
}
