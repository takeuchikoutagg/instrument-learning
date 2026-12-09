import { keepPreviousData, useInfiniteQuery, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import type { ListFilters } from '../features/listFilters'
import { ApiError, apiFetch } from './client'
import { progressQueryKey } from './progress'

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

export type ImageCredit = {
  author: string | null
  license: string | null
  source_url: string | null
}

// みんなの習得状況のユーザー（ニックネームとアイコンだけ。メールアドレスは来ない）
export type UserSummary = {
  id: number
  nickname: string
  avatar_url: string | null
  me: boolean
}

export type Everyone = {
  users: number
  learned: number
  rate: number
  learned_users: UserSummary[]
  unlearned_users: UserSummary[]
  more_learned: number
  more_unlearned: number
}

export type InstrumentDetail = InstrumentCard & {
  image_credit: ImageCredit
  everyone: Everyone
}

export const instrumentQueryKey = (id: number) => ['instrument', id] as const

// 器具詳細。存在しない器具（404）は null
export function useInstrument(id: number) {
  return useQuery({
    queryKey: instrumentQueryKey(id),
    queryFn: async (): Promise<InstrumentDetail | null> => {
      try {
        return await apiFetch<InstrumentDetail>(`/api/instruments/${id}`)
      } catch (error) {
        if (error instanceof ApiError && error.status === 404) return null
        throw error
      }
    },
    enabled: Number.isInteger(id) && id > 0,
  })
}

// 自分の習得状況を1件切り替える（PUT で習得済み、DELETE で未習得）
export function useSetLearned() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: ({ id, learned }: { id: number; learned: boolean }) =>
      apiFetch<void>(`/api/instruments/${id}/learning`, { method: learned ? 'PUT' : 'DELETE' }),
    onSuccess: (_data, { id, learned }) => {
      queryClient.setQueryData<InstrumentDetail | null>(instrumentQueryKey(id), (old) => (old ? { ...old, learned } : old))
      // ホームの進捗と一覧のバッジを新しくする（設計7-4）
      void queryClient.invalidateQueries({ queryKey: progressQueryKey })
      void queryClient.invalidateQueries({ queryKey: ['instruments'] })
      // この器具の「みんなの習得状況」（人数と、自分が覚えている人・まだの人のどちらにいるか）も新しくする。
      // 「すべて表示」で読み込んだ全員の一覧（[...instrumentQueryKey(id), 'all_users']）も含む
      void queryClient.invalidateQueries({ queryKey: instrumentQueryKey(id) })
    },
  })
}

export type LearningChange = { instrument_id: number; learned: boolean }

// 編集モードの保存：習得状況をまとめて変える（PATCH /api/learnings）
export function useSaveLearnings() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (changes: LearningChange[]) => apiFetch<void>('/api/learnings', { method: 'PATCH', body: { changes } }),
    onSuccess: () => {
      // ホームの進捗・一覧・詳細を新しくする（設計7-4）
      void queryClient.invalidateQueries({ queryKey: progressQueryKey })
      void queryClient.invalidateQueries({ queryKey: ['instruments'] })
      void queryClient.invalidateQueries({ queryKey: ['instrument'] })
    },
  })
}

// みんなの習得状況の「すべて表示」：ユーザー一覧を全員分取得する
export function useEveryoneAll(id: number, enabled: boolean) {
  return useQuery({
    queryKey: [...instrumentQueryKey(id), 'all_users'],
    queryFn: async () => (await apiFetch<InstrumentDetail>(`/api/instruments/${id}?all_users=true`)).everyone,
    enabled,
  })
}
