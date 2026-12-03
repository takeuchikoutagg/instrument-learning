// 器具一覧の絞り込み条件と URL の変換（設計7-1）。例：/instruments?status=unlearned&dept=1,2&q=ペア

export type Status = 'all' | 'learned' | 'unlearned'

export type ListFilters = {
  q: string
  status: Status
  departmentIds: number[]
}

export const STATUS_OPTIONS: { value: Status; label: string }[] = [
  { value: 'all', label: 'すべて' },
  { value: 'learned', label: '習得済み' },
  { value: 'unlearned', label: '未習得' },
]

export function parseFilters(params: URLSearchParams): ListFilters {
  const status = params.get('status')
  return {
    q: params.get('q') ?? '',
    status: status === 'learned' || status === 'unlearned' ? status : 'all',
    departmentIds: [
      ...new Set(
        (params.get('dept') ?? '')
          .split(',')
          .map(Number)
          .filter((id) => Number.isInteger(id) && id > 0),
      ),
    ],
  }
}

export function filtersToSearch({ q, status, departmentIds }: ListFilters): string {
  const params = new URLSearchParams()
  if (q) params.set('q', q)
  if (status !== 'all') params.set('status', status)
  if (departmentIds.length) params.set('dept', departmentIds.join(','))
  return params.toString()
}

export function hasFilters({ q, status, departmentIds }: ListFilters): boolean {
  return q !== '' || status !== 'all' || departmentIds.length > 0
}
