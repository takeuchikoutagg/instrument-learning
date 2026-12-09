import { screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it } from 'vitest'
import { emptyProgress, me, mockFetch, renderApp } from '../test/helpers'

const metzenbaum = {
  id: 4,
  name: 'メッツェンバウム剪刀',
  image_url: null,
  departments: [
    { id: 2, name: '消化器外科' },
    { id: 3, name: '泌尿器科' },
  ],
  learned: false,
  image_credit: { author: null, license: null, source_url: null },
  everyone: {
    users: 2, learned: 1, rate: 50,
    learned_users: [{ id: 8, nickname: 'さとう', avatar_url: null, me: false }],
    unlearned_users: [{ id: 1, nickname: 'たなか', avatar_url: null, me: true }],
    more_learned: 0, more_unlearned: 0,
  },
}

type Handler = (method: string) => { status: number; body?: unknown }

// 詳細と習得状況の API を差し替える。送られた PUT・DELETE を記録する。
// 本物のサーバーと同じく、保存できたら詳細の learned も変わる（保存のあとに詳細を読み直すため）
function mockApi({ detail = metzenbaum as unknown, detailStatus = 200, learning = (() => ({ status: 204 })) as Handler } = {}) {
  const sent: string[] = []
  let learned = (detail as { learned?: boolean }).learned
  mockFetch((url, init) => {
    if (url === '/api/instruments/4/learning') {
      const method = init.method ?? 'GET'
      sent.push(method)
      const res = learning(method)
      if (res.status < 300) learned = method === 'PUT'
      return res
    }
    if (url.startsWith('/api/instruments/')) {
      return { status: detailStatus, body: learned === undefined ? detail : { ...(detail as object), learned } }
    }
    if (url.startsWith('/api/instruments')) return { status: 200, body: { instruments: [], total: 0, next_cursor: null } }
    if (url === '/api/progress') return { status: 200, body: emptyProgress }
    return { status: 200, body: me }
  })
  return sent
}

describe('器具詳細画面', () => {
  it('名前・診療科のタグ・仮画像のクレジット・習得の目安・みんなの習得状況を表示する', async () => {
    mockApi()
    renderApp('/instruments/4')

    expect(await screen.findByRole('heading', { name: 'メッツェンバウム剪刀' })).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'メッツェンバウム剪刀の写真' })).toBeInTheDocument()
    expect(screen.getByText('画像：仮画像')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: '消化器外科' })).toHaveAttribute('href', '/instruments?dept=2')
    expect(screen.getByRole('link', { name: '泌尿器科' })).toHaveAttribute('href', '/instruments?dept=3')
    expect(screen.getByText('未習得')).toBeInTheDocument()
    expect(screen.getByText('写真を見ただけで名前が言えたら『習得済み』にしましょう')).toBeInTheDocument()
    expect(screen.getByText('2人中1人が習得済み（50％）')).toBeInTheDocument()
  })

  it('写真がある器具は、作者・ライセンス・出典のリンクを表示する', async () => {
    mockApi({
      detail: {
        ...metzenbaum,
        image_url: '/rails/active_storage/blobs/x/metzenbaum.jpg',
        image_credit: { author: '山田', license: 'CC BY 4.0', source_url: 'https://example.com/m' },
      },
    })
    renderApp('/instruments/4')

    expect(await screen.findByText(/画像：山田／CC BY 4.0／/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: '出典' })).toHaveAttribute('href', 'https://example.com/m')
    expect(screen.getByRole('img', { name: 'メッツェンバウム剪刀の写真' })).toHaveAttribute('src', '/rails/active_storage/blobs/x/metzenbaum.jpg')
  })

  it('スイッチを入れると PUT を送り、「習得済みにしました」と出て、表示が「習得済み」になる', async () => {
    const sent = mockApi()
    renderApp('/instruments/4')

    const toggle = await screen.findByRole('switch', { name: '習得済みにする' })
    expect(toggle).not.toBeChecked()
    await userEvent.click(toggle)

    expect(await screen.findByRole('status')).toHaveTextContent('習得済みにしました')
    expect(sent).toEqual(['PUT'])
    expect(screen.getByRole('switch')).toBeChecked()
    expect(screen.getByText('習得済み')).toBeInTheDocument()
  })

  it('スイッチを入れると、みんなの習得状況も新しくなる（自分が「覚えている人」に移る）', async () => {
    // サーバーの状態：PUT のあとは、自分が習得済みとして数えられる
    let learned = false
    mockFetch((url, init) => {
      if (url === '/api/instruments/4/learning') {
        learned = init.method === 'PUT'
        return { status: 204 }
      }
      if (url.startsWith('/api/instruments/')) {
        const tanaka = { id: 1, nickname: 'たなか', avatar_url: null, me: true }
        const sato = { id: 8, nickname: 'さとう', avatar_url: null, me: false }
        return {
          status: 200,
          body: {
            ...metzenbaum,
            learned,
            everyone: learned
              ? { ...metzenbaum.everyone, learned: 2, rate: 100, learned_users: [sato, tanaka], unlearned_users: [] }
              : metzenbaum.everyone,
          },
        }
      }
      if (url.startsWith('/api/instruments')) return { status: 200, body: { instruments: [], total: 0, next_cursor: null } }
      if (url === '/api/progress') return { status: 200, body: emptyProgress }
      return { status: 200, body: me }
    })
    renderApp('/instruments/4')

    expect(await screen.findByText('2人中1人が習得済み（50％）')).toBeInTheDocument()
    await userEvent.click(screen.getByRole('switch', { name: '習得済みにする' }))

    expect(await screen.findByText('2人中2人が習得済み（100％）')).toBeInTheDocument()
  })

  it('スイッチを切ると DELETE を送り、「未習得に戻しました」と出る', async () => {
    const sent = mockApi({ detail: { ...metzenbaum, learned: true } })
    renderApp('/instruments/4')

    await userEvent.click(await screen.findByRole('switch'))

    expect(await screen.findByRole('status')).toHaveTextContent('未習得に戻しました')
    expect(sent).toEqual(['DELETE'])
    expect(screen.getByRole('switch')).not.toBeChecked()
  })

  it('保存に失敗したら、スイッチが元に戻り「保存できませんでした」と出る', async () => {
    mockApi({ learning: () => ({ status: 500, body: null }) })
    renderApp('/instruments/4')

    await userEvent.click(await screen.findByRole('switch'))

    expect(await screen.findByRole('status')).toHaveTextContent('保存できませんでした。時間をおいてお試しください')
    await waitFor(() => expect(screen.getByRole('switch')).not.toBeChecked())
    expect(screen.getByText('未習得')).toBeInTheDocument()
  })

  it('存在しない器具（404）なら一覧へ移動する', async () => {
    mockApi({ detailStatus: 404, detail: { errors: { base: ['見つかりませんでした'] } } })
    renderApp('/instruments/4')

    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/instruments$/))
  })

  it('URL を直接開いたときの「戻る」は一覧へ', async () => {
    mockApi()
    renderApp('/instruments/4')

    await userEvent.click(await screen.findByRole('button', { name: '戻る' }))
    await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/instruments$/))
  })
})
