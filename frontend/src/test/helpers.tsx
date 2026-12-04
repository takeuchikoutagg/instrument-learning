import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { render } from '@testing-library/react'
import { createMemoryRouter, Outlet, RouterProvider, useLocation } from 'react-router'
import { vi } from 'vitest'
import { routes } from '../App'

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
export const emptyProgress = { overall: { total: 0, learned: 0, rate: 0 }, departments: [] }

// ログイン中の状態。/api/progress には進捗、それ以外には自分の情報を返す
export function loggedIn(url: string): MockResponse {
  return url === '/api/progress' ? { status: 200, body: emptyProgress } : { status: 200, body: me }
}

function CurrentPath() {
  const location = useLocation()
  return <div data-testid="path">{location.pathname + location.search}</div>
}

// アプリ全体の画面を、指定した URL から表示する。今の URL は data-testid="path" で確かめる
export function renderApp(path: string) {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false }, mutations: { retry: false } } })
  const router = createMemoryRouter(
    [
      {
        element: (
          <>
            <Outlet />
            <CurrentPath />
          </>
        ),
        children: routes,
      },
    ],
    { initialEntries: [path] },
  )
  return render(
    <QueryClientProvider client={queryClient}>
      <RouterProvider router={router} />
    </QueryClientProvider>,
  )
}
