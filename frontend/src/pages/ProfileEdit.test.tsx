import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { emptyProgress, me, mockFetch, renderApp } from '../test/helpers'

type Sent = FormData[]

// /api/me の PATCH を記録する。保存後の自分の情報は送った内容から作る
function mockApi({ current = me as { id: number; nickname: string; avatar_url: string | null }, fail = null as null | object } = {}) {
  const sent: Sent = []
  mockFetch((url, init) => {
    if (url === '/api/me' && init.method === 'PATCH') {
      const form = init.body as FormData
      sent.push(form)
      if (fail) return { status: 422, body: fail }
      const avatar = form.get('avatar') ? '/rails/active_storage/blobs/redirect/new/avatar.webp' : form.get('remove_avatar') ? null : current.avatar_url
      return { status: 200, body: { ...current, nickname: form.get('nickname'), avatar_url: avatar } }
    }
    if (url === '/api/progress') return { status: 200, body: emptyProgress }
    return { status: 200, body: current }
  })
  return sent
}

const png = (bytes = 10) => new File([new Uint8Array(bytes)], 'face.png', { type: 'image/png' })
const preview = () => screen.getByTestId('avatar-preview')

beforeEach(() => {
  // jsdom には URL.createObjectURL がないので代わりを置く
  vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: () => 'blob:preview', revokeObjectURL: () => {} }))
})

describe('プロフィール編集', () => {
  it('今のニックネームが入っていて、入力するとプレビューの頭文字がその場で変わる', async () => {
    mockApi()
    renderApp('/profile')

    const input = await screen.findByRole('textbox', { name: /ニックネーム/ })
    expect(input).toHaveValue('たなか')
    expect(preview()).toHaveTextContent('た')

    await userEvent.clear(input)
    await userEvent.type(input, 'すずき')
    expect(preview()).toHaveTextContent('す')
    expect(screen.getByText('ニックネームとプロフィール画像は、ログインしている全ユーザーに表示されます。')).toBeInTheDocument()
  })

  it('画像を選ぶとプレビューが画像になり、「画像を削除」が押せるようになる。削除すると頭文字に戻る', async () => {
    mockApi()
    renderApp('/profile')

    const remove = await screen.findByRole('button', { name: '画像を削除' })
    expect(remove).toBeDisabled()

    await userEvent.upload(screen.getByLabelText('プロフィール画像を選ぶ'), png())
    expect(preview().querySelector('img')).toHaveAttribute('src', 'blob:preview')
    expect(remove).toBeEnabled()

    await userEvent.click(remove)
    expect(preview()).toHaveTextContent('た')
    expect(remove).toBeDisabled()
  })

  it('JPEG／PNG／WebP 以外と、5MB を超える画像はエラー', async () => {
    mockApi()
    renderApp('/profile')
    const input = await screen.findByLabelText('プロフィール画像を選ぶ')

    await userEvent.upload(input, new File(['%PDF'], 'doc.pdf', { type: 'application/pdf' }), { applyAccept: false })
    expect(screen.getByRole('alert')).toHaveTextContent('JPEG／PNG／WebPの画像を選んでください')

    await userEvent.upload(input, png(5 * 1024 * 1024 + 1))
    expect(screen.getByRole('alert')).toHaveTextContent('5MB以下の画像を選んでください')
    expect(screen.getByRole('button', { name: '画像を削除' })).toBeDisabled()
  })

  it('保存するとニックネームと画像を送り、ホームへ移動して「プロフィールを保存しました」と出る。右上のアイコンも変わる', async () => {
    const sent = mockApi()
    renderApp('/profile')

    const input = await screen.findByRole('textbox', { name: /ニックネーム/ })
    await userEvent.clear(input)
    await userEvent.type(input, 'すずき')
    const file = png()
    await userEvent.upload(screen.getByLabelText('プロフィール画像を選ぶ'), file)
    await userEvent.click(screen.getByRole('button', { name: '保存する' }))

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
    expect(await screen.findByRole('status')).toHaveTextContent('プロフィールを保存しました')
    expect(sent).toHaveLength(1)
    expect(sent[0].get('nickname')).toBe('すずき')
    expect(sent[0].get('avatar')).toBe(file)
    expect(sent[0].get('remove_avatar')).toBeNull()
    const homeLink = screen.getByRole('link', { name: 'ホームへ（すずき）' })
    expect(homeLink.querySelector('img')).toHaveAttribute('src', '/rails/active_storage/blobs/redirect/new/avatar.webp')
  })

  it('今の画像を削除して保存すると remove_avatar を送る', async () => {
    const sent = mockApi({ current: { ...me, avatar_url: '/rails/active_storage/blobs/redirect/old/avatar.webp' } })
    renderApp('/profile')

    await userEvent.click(await screen.findByRole('button', { name: '画像を削除' }))
    await userEvent.click(screen.getByRole('button', { name: '保存する' }))

    await waitFor(() => expect(sent).toHaveLength(1))
    expect(sent[0].get('remove_avatar')).toBe('true')
    expect(sent[0].get('avatar')).toBeNull()
  })

  it('ニックネームが空なら送らずにエラーを出す', async () => {
    const sent = mockApi()
    renderApp('/profile')

    await userEvent.clear(await screen.findByRole('textbox', { name: /ニックネーム/ }))
    await userEvent.click(screen.getByRole('button', { name: '保存する' }))

    expect(screen.getByRole('alert')).toHaveTextContent('ニックネームは1〜20文字で入力してください')
    expect(sent).toHaveLength(0)
  })

  it('サーバーの入力エラー（422）を項目名つきで表示し、画面にとどまる', async () => {
    mockApi({ fail: { errors: { avatar: ['は JPEG／PNG／WebP の画像を選んでください'] } } })
    renderApp('/profile')

    await userEvent.upload(await screen.findByLabelText('プロフィール画像を選ぶ'), png())
    await userEvent.click(screen.getByRole('button', { name: '保存する' }))

    expect(await screen.findByRole('alert')).toHaveTextContent('プロフィール画像は JPEG／PNG／WebP の画像を選んでください')
    expect(screen.getByTestId('path')).toHaveTextContent('/profile')
  })
})
