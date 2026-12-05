import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { ApiError, apiFetch } from './client'

// 自分の情報。メールアドレスはサーバーから返ってこない（要件3-3）
export type Me = {
  id: number
  nickname: string
  avatar_url: string | null
}

export const meQueryKey = ['me'] as const

// ログインしていなければ null
export function useMe() {
  return useQuery({
    queryKey: meQueryKey,
    queryFn: async (): Promise<Me | null> => {
      try {
        return await apiFetch<Me>('/api/me')
      } catch (error) {
        if (error instanceof ApiError && error.status === 401) return null
        throw error
      }
    },
    staleTime: Infinity,
    retry: false,
  })
}

export type LoginParams = { email: string; password: string }
export type RegisterParams = LoginParams & { nickname: string }

export function useLogin() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (params: LoginParams) => apiFetch<Me>('/api/session', { method: 'POST', body: params }),
    onSuccess: (me) => queryClient.setQueryData(meQueryKey, me),
  })
}

// 「デモで試す」：登録せずに、デモ用ユーザーでログインする（要件3-4）
export function useDemoLogin() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: () => apiFetch<Me>('/api/demo_session', { method: 'POST' }),
    onSuccess: (me) => queryClient.setQueryData(meQueryKey, me),
  })
}

export function useRegister() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (params: RegisterParams) => apiFetch<Me>('/api/registration', { method: 'POST', body: params }),
    onSuccess: (me) => queryClient.setQueryData(meQueryKey, me),
  })
}

export function useLogout() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: () => apiFetch<void>('/api/session', { method: 'DELETE' }),
    onSuccess: () => {
      // 前のユーザーのデータを残さない
      queryClient.removeQueries({ predicate: (query) => query.queryKey[0] !== meQueryKey[0] })
      queryClient.setQueryData(meQueryKey, null)
    },
  })
}

// プロフィールの変更（PATCH /api/me）。nickname・avatar・remove_avatar を FormData で送る
export function useUpdateProfile() {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (form: FormData) => apiFetch<Me>('/api/me', { method: 'PATCH', body: form }),
    onSuccess: (me) => {
      queryClient.setQueryData(meQueryKey, me)
      // みんなの習得状況・他のユーザーのホームに出ているアイコンとニックネームも新しくする
      void queryClient.invalidateQueries({ queryKey: ['instrument'] })
      void queryClient.invalidateQueries({ queryKey: ['user'] })
    },
  })
}
