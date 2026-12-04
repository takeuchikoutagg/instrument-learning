import { screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { describe, expect, it } from 'vitest'
import { emptyProgress, me, mockFetch, renderApp } from '../test/helpers'

function card(id: number, name: string, learned: boolean) {
  return { id, name, image_url: null, departments: [{ id: 2, name: '消化器外科' }], learned }
}
const list = {
  instruments: [card(1, 'ペアン鉗子', true), card(2, 'コッヘル鉗子', false), card(3, 'モスキート鉗子', false)],
  total: 3,
  next_cursor: null,
}

// 一覧と PATCH /api/learnings を差し替える。送られた変更を記録する
function mockApi({ saveStatus = 204 } = {}) {
  const saved: unknown[] = []
  mockFetch((url, init) => {
    if (url === '/api/learnings') {
      saved.push(JSON.parse(String(init.body)))
      return saveStatus === 204 ? { status: 204 } : { status: saveStatus, body: null }
    }
    if (url.startsWith('/api/instruments')) return { status: 200, body: list }
    if (url === '/api/progress') return { status: 200, body: emptyProgress }
    return { status: 200, body: me }
  })
  return saved
}

const editBar = () => screen.getByText(/^変更/).closest('.edit-bar') as HTMLElement
const count = () => within(editBar()).getByText(/^\d+$/).textContent

async function startEdit() {
  await userEvent.click(await screen.findByRole('button', { name: '編集' }))
}

describe('器具一覧の編集モード', () => {
  it('「編集」を押すと編集モードになり、カードは詳細へのリンクではなく切り替えボタンになる', async () => {
    mockApi()
    renderApp('/instruments')
    await startEdit()

    expect(screen.getByText(/^編集モード：/)).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: '編集' })).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'コッヘル鉗子（未習得）：タップで切り替え' })).toBeInTheDocument()
    expect(screen.queryByRole('link', { name: /コッヘル鉗子/ })).not.toBeInTheDocument()
    expect(count()).toBe('0')
    expect(screen.getByRole('button', { name: '保存' })).toBeDisabled()
  })

  it('カードを押すと切り替わって件数が増え、もう一度押すと元に戻って件数が減る', async () => {
    mockApi()
    renderApp('/instruments')
    await startEdit()

    await userEvent.click(screen.getByRole('button', { name: /^コッヘル鉗子/ }))
    const kocher = screen.getByRole('button', { name: 'コッヘル鉗子（習得済み）：タップで切り替え' })
    expect(kocher).toHaveClass('item-changed')
    expect(count()).toBe('1')

    await userEvent.click(kocher)
    expect(screen.getByRole('button', { name: 'コッヘル鉗子（未習得）：タップで切り替え' })).not.toHaveClass('item-changed')
    expect(count()).toBe('0')
  })

  it('保存すると変更した分だけ送り、「◯件の習得状況を保存しました」と出て、普段の一覧に戻る', async () => {
    const saved = mockApi()
    renderApp('/instruments')
    await startEdit()

    await userEvent.click(screen.getByRole('button', { name: /^コッヘル鉗子/ }))
    await userEvent.click(screen.getByRole('button', { name: /^ペアン鉗子/ }))
    await userEvent.click(screen.getByRole('button', { name: '保存' }))

    expect(await screen.findByRole('status')).toHaveTextContent('2件の習得状況を保存しました')
    expect(saved).toEqual([
      {
        changes: [
          { instrument_id: 2, learned: true },
          { instrument_id: 1, learned: false },
        ],
      },
    ])
    expect(screen.queryByText(/^編集モード：/)).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: '編集' })).toBeInTheDocument()
  })

  it('保存に失敗したら、編集モードと変更を残したまま「保存できませんでした」と出る', async () => {
    mockApi({ saveStatus: 500 })
    renderApp('/instruments')
    await startEdit()

    await userEvent.click(screen.getByRole('button', { name: /^コッヘル鉗子/ }))
    await userEvent.click(screen.getByRole('button', { name: '保存' }))

    expect(await screen.findByRole('status')).toHaveTextContent('保存できませんでした。時間をおいてお試しください')
    expect(screen.getByText(/^編集モード：/)).toBeInTheDocument()
    expect(count()).toBe('1')
  })

  describe('キャンセル', () => {
    it('変更がなければ確認せずに普段の一覧に戻る', async () => {
      mockApi()
      renderApp('/instruments')
      await startEdit()

      await userEvent.click(screen.getByRole('button', { name: 'キャンセル' }))

      expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
      expect(screen.getByRole('button', { name: '編集' })).toBeInTheDocument()
    })

    it('変更があれば確認する。「戻る」なら編集を続け、「破棄する」なら元に戻る', async () => {
      const saved = mockApi()
      renderApp('/instruments')
      await startEdit()
      await userEvent.click(screen.getByRole('button', { name: /^コッヘル鉗子/ }))

      await userEvent.click(screen.getByRole('button', { name: 'キャンセル' }))
      const dialog = screen.getByRole('dialog', { name: '変更を破棄しますか？' })
      expect(dialog).toHaveTextContent('保存していない変更が1件あります。破棄すると元の状態に戻ります。')
      await userEvent.click(within(dialog).getByRole('button', { name: '戻る' }))
      expect(count()).toBe('1')

      await userEvent.click(screen.getByRole('button', { name: 'キャンセル' }))
      await userEvent.click(within(screen.getByRole('dialog')).getByRole('button', { name: '破棄する' }))
      expect(screen.getByRole('link', { name: 'コッヘル鉗子（未習得）' })).toBeInTheDocument()
      expect(saved).toEqual([])
    })
  })

  describe('保存せずに画面を離れるとき', () => {
    it('変更があるまま「戻る」を押すと確認する。「戻る」ならとどまり、「破棄する」なら移動する', async () => {
      mockApi()
      renderApp('/instruments')
      await startEdit()
      await userEvent.click(screen.getByRole('button', { name: /^コッヘル鉗子/ }))

      await userEvent.click(screen.getByRole('button', { name: '戻る' }))
      const dialog = await screen.findByRole('dialog', { name: '変更を破棄しますか？' })
      await userEvent.click(within(dialog).getByRole('button', { name: '戻る' }))
      expect(screen.getByTestId('path')).toHaveTextContent(/^\/instruments$/)
      expect(count()).toBe('1')

      await userEvent.click(screen.getByRole('button', { name: '戻る' }))
      await userEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: '破棄する' }))
      await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
    })

    it('変更がなければ確認せずに移動する', async () => {
      mockApi()
      renderApp('/instruments')
      await startEdit()

      await userEvent.click(screen.getByRole('link', { name: 'ホームへ（たなか）' }))
      await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent(/^\/$/))
    })

    it('編集中に絞り込みを変えても確認せず、変更は残る', async () => {
      mockApi()
      renderApp('/instruments')
      await startEdit()
      await userEvent.click(screen.getByRole('button', { name: /^コッヘル鉗子/ }))

      await userEvent.click(screen.getByRole('radio', { name: '未習得' }))

      await waitFor(() => expect(screen.getByTestId('path')).toHaveTextContent('/instruments?status=unlearned'))
      expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
      expect(count()).toBe('1')
    })
  })
})
