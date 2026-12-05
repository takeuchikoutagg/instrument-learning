import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it } from 'vitest'
import { loggedIn, me, mockFetch, renderApp, unauthorized } from '../test/helpers'

describe('ログイン画面', () => {
  it('空欄で送るとエラーを表示し、API は呼ばない', async () => {
    const fetch = mockFetch(() => unauthorized)
    renderApp('/login')

    await userEvent.click(await screen.findByRole('button', { name: 'ログイン' }))

    expect(screen.getByRole('alert')).toHaveTextContent('メールアドレスとパスワードを入力してください')
    expect(fetch.mock.calls.filter(([url]) => url === '/api/session')).toHaveLength(0)
  })

  it('ログインに成功するとホームへ移動する', async () => {
    let loggedInNow = false
    mockFetch((url) => {
      if (url === '/api/session') {
        loggedInNow = true
        return { status: 200, body: me }
      }
      return loggedInNow ? loggedIn(url) : unauthorized
    })
    renderApp('/login')

    await userEvent.type(await screen.findByLabelText('メールアドレス'), 'tanaka@example.com')
    await userEvent.type(screen.getByLabelText('パスワード'), 'password123')
    await userEvent.click(screen.getByRole('button', { name: 'ログイン' }))

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
    expect(screen.getByText('たなか')).toBeInTheDocument()
  })

  it('メールアドレスかパスワードが違うとサーバーのメッセージを表示する', async () => {
    mockFetch((url) =>
      url === '/api/session'
        ? { status: 401, body: { errors: { base: ['メールアドレスまたはパスワードが違います'] } } }
        : unauthorized,
    )
    renderApp('/login')

    await userEvent.type(await screen.findByLabelText('メールアドレス'), 'tanaka@example.com')
    await userEvent.type(screen.getByLabelText('パスワード'), 'wrong-password')
    await userEvent.click(screen.getByRole('button', { name: 'ログイン' }))

    expect(await screen.findByRole('alert')).toHaveTextContent('メールアドレスまたはパスワードが違います')
    expect(screen.getByTestId('path')).toHaveTextContent('/login')
  })

  it('「デモで試す」を押すと /api/demo_session に POST し、デモユーザーでホームへ移動する', async () => {
    const demoMe = { id: 99, nickname: 'デモユーザー', avatar_url: null }
    let started = false
    const fetch = mockFetch((url) => {
      if (url === '/api/demo_session') {
        started = true
        return { status: 201, body: demoMe }
      }
      if (url === '/api/progress') return { status: 200, body: { overall: { total: 26, learned: 8, rate: 31 }, departments: [] } }
      return started ? { status: 200, body: demoMe } : unauthorized
    })
    renderApp('/login')

    const button = await screen.findByRole('button', { name: 'デモで試す' })
    expect(button).toBeEnabled()
    expect(screen.getByText('登録せずに、サンプルデータで操作を試せます')).toBeInTheDocument()
    expect(screen.queryByText(/準備中/)).not.toBeInTheDocument()

    await userEvent.click(button)

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
    expect(await screen.findByText('31％')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'ホームへ（デモユーザー）' })).toBeInTheDocument()
    const posted = fetch.mock.calls.find(([url]) => url === '/api/demo_session')
    expect(posted?.[1]?.method).toBe('POST')
  })

  it('回数の制限（429）にかかったら、メッセージを表示してログイン画面にとどまる', async () => {
    mockFetch((url) =>
      url === '/api/demo_session'
        ? { status: 429, body: { errors: { base: ['試す回数が多すぎます。しばらくしてからお試しください'] } } }
        : unauthorized,
    )
    renderApp('/login')

    await userEvent.click(await screen.findByRole('button', { name: 'デモで試す' }))

    expect(await screen.findByRole('alert')).toHaveTextContent('試す回数が多すぎます。しばらくしてからお試しください')
    expect(screen.getByTestId('path')).toHaveTextContent('/login')
  })
})
