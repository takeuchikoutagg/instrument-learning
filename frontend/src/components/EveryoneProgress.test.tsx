import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it } from 'vitest'
import { emptyProgress, me, mockFetch, renderApp } from '../test/helpers'

const user = (id: number, nickname: string, isMe = false) => ({ id, nickname, avatar_url: null, me: isMe })

function detail(everyone: object) {
  return {
    id: 1, name: 'ペアン鉗子', image_url: null, departments: [{ id: 2, name: '消化器外科' }], learned: true,
    image_credit: { author: null, license: null, source_url: null },
    everyone,
  }
}

const tenUsers = {
  users: 10, learned: 9, rate: 90,
  learned_users: [user(2, 'さとう'), user(3, 'すずき'), user(1, 'たなか', true)],
  unlearned_users: [user(9, 'なかむら')],
  more_learned: 0, more_unlearned: 0,
}

function mockApi(first: object, all?: object) {
  const urls: string[] = []
  mockFetch((url) => {
    if (url.startsWith('/api/instruments/1')) {
      urls.push(url)
      return { status: 200, body: detail(url.includes('all_users=true') ? all! : first) }
    }
    if (url === '/api/progress') return { status: 200, body: emptyProgress }
    return { status: 200, body: me }
  })
  return urls
}

describe('器具詳細のみんなの習得状況', () => {
  it('人数・率、覚えている人・まだの人のアイコン一覧を表示し、自分に「（あなた）」を添える', async () => {
    mockApi(tenUsers)
    renderApp('/instruments/1')

    expect(await screen.findByText('10人中9人が習得済み（90％）')).toBeInTheDocument()
    expect(screen.getByText('あなたを含む、登録している全ユーザーの人数です')).toBeInTheDocument()
    expect(screen.getByRole('progressbar', { name: 'みんなの習得率' })).toHaveAttribute('aria-valuenow', '90')

    const learned = screen.getByRole('list', { name: '覚えている人' })
    expect(within(learned).getAllByRole('link').map((a) => a.textContent)).toEqual(['ささとう', 'すすずき', 'たたなか（あなた）'])
    expect(within(screen.getByRole('list', { name: 'まだの人' })).getByRole('link')).toHaveTextContent('なかむら')
    expect(screen.getByText('アイコンをタップすると、その人のホーム画面を見られます')).toBeInTheDocument()
  })

  it('アイコンのリンク先：他の人はその人のホーム、自分は自分のホーム', async () => {
    mockApi(tenUsers)
    renderApp('/instruments/1')

    const learned = await screen.findByRole('list', { name: '覚えている人' })
    expect(within(learned).getByRole('link', { name: /さとう/ })).toHaveAttribute('href', '/users/2')
    expect(within(learned).getByRole('link', { name: /たなか/ })).toHaveAttribute('href', '/')
  })

  it('0人のグループは「いません」', async () => {
    mockApi({ ...tenUsers, users: 3, learned: 3, rate: 100, unlearned_users: [] })
    renderApp('/instruments/1')

    expect(await screen.findByText('いません')).toBeInTheDocument()
  })

  it('20人を超えると「他◯人をすべて表示」が出て、押すと全員を取得して表示する', async () => {
    const first = Array.from({ length: 20 }, (_, n) => user(n + 10, `ユーザー${n + 1}`))
    const all = [...first, ...Array.from({ length: 5 }, (_, n) => user(n + 30, `ユーザー${n + 21}`))]
    const urls = mockApi(
      { users: 26, learned: 1, rate: 4, learned_users: [user(1, 'たなか', true)], unlearned_users: first, more_learned: 0, more_unlearned: 5 },
      { users: 26, learned: 1, rate: 4, learned_users: [user(1, 'たなか', true)], unlearned_users: all, more_learned: 0, more_unlearned: 0 },
    )
    renderApp('/instruments/1')

    const unlearned = await screen.findByRole('list', { name: 'まだの人' })
    expect(within(unlearned).getAllByRole('link')).toHaveLength(20)

    await userEvent.click(screen.getByRole('button', { name: '他5人をすべて表示' }))

    await waitFor(() => expect(within(screen.getByRole('list', { name: 'まだの人' })).getAllByRole('link')).toHaveLength(25))
    expect(urls).toContain('/api/instruments/1?all_users=true')
    expect(screen.queryByRole('button', { name: /すべて表示/ })).not.toBeInTheDocument()
  })
})
