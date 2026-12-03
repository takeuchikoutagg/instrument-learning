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

  it('「デモで試す」は準備中のため押せない', async () => {
    mockFetch(() => unauthorized)
    renderApp('/login')

    expect(await screen.findByRole('button', { name: 'デモで試す' })).toBeDisabled()
  })
})
