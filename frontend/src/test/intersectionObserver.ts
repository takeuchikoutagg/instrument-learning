// jsdom には IntersectionObserver がないので、テストから「見えた」ことにできる代わりを置く
type Callback = (entries: { isIntersecting: boolean; target: Element }[]) => void

const observers = new Set<{ callback: Callback; targets: Set<Element> }>()

class MockIntersectionObserver {
  private entry: { callback: Callback; targets: Set<Element> }

  constructor(callback: Callback) {
    this.entry = { callback, targets: new Set() }
    observers.add(this.entry)
  }
  observe(target: Element) {
    this.entry.targets.add(target)
  }
  unobserve(target: Element) {
    this.entry.targets.delete(target)
  }
  disconnect() {
    observers.delete(this.entry)
  }
  takeRecords() {
    return []
  }
}

export function installIntersectionObserver() {
  globalThis.IntersectionObserver = MockIntersectionObserver as unknown as typeof IntersectionObserver
}

// 監視されている要素が画面に入ったことにする
export function triggerIntersection(target: Element) {
  observers.forEach(({ callback, targets }) => {
    if (targets.has(target)) callback([{ isIntersecting: true, target }])
  })
}

export function observing(target: Element): boolean {
  return [...observers].some(({ targets }) => targets.has(target))
}
