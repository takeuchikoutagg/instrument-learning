import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { render } from '@testing-library/react'
import { MemoryRouter, useLocation } from 'react-router'
import { vi } from 'vitest'
import { AppRoutes } from '../App'

type MockResponse = { status: number; body?: unknown }
type Handler = (url: string, init: RequestInit) => MockResponse

// fetch を差し替える。呼ばれた内容は戻り値の mock.calls で確かめる
export function mockFetch(handler: Handler) {
  const fn = vi.fn(async (input: RequestInfo | URL, init: RequestInit = {}) => {
    const { status, body } = handler(String(input), init)
    return new Response(status === 204 ? null : JSON.stringify(body ?? {}), {
      status,
      headers: { 'Content-Type': 'application/json' },
    })
  })
  vi.stubGlobal('fetch', fn)
  return fn
}

export const me = { id: 1, nickname: 'たなか', avatar_url: null }
export const unauthorized = { status: 401, body: { errors: { base: ['ログインしてください'] } } }

function CurrentPath() {
  return <div data-testid="path">{useLocation().pathname}</div>
}

export function renderApp(path: string) {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false }, mutations: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={[path]}>
        <AppRoutes />
        <CurrentPath />
      </MemoryRouter>
    </QueryClientProvider>,
  )
}
