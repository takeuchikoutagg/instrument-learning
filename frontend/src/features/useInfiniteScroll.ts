import { useEffect, useRef } from 'react'

type Options = {
  hasNextPage: boolean
  isFetchingNextPage: boolean
  fetchNextPage: () => unknown
}

// 無限スクロール：返した ref を一覧の一番下の目印に付けると、
// それが画面に近づいたときに続きを読み込む（器具一覧・他のユーザーのホームで使う）
export function useInfiniteScroll({ hasNextPage, isFetchingNextPage, fetchNextPage }: Options) {
  const sentinel = useRef<HTMLDivElement>(null)

  useEffect(() => {
    const target = sentinel.current
    if (!target || !hasNextPage) return
    const observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting) && !isFetchingNextPage) void fetchNextPage()
      },
      { rootMargin: '200px' },
    )
    observer.observe(target)
    return () => observer.disconnect()
  }, [hasNextPage, isFetchingNextPage, fetchNextPage])

  return sentinel
}
