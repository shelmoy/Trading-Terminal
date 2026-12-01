import { describe, expect, it } from 'vitest'
import { renkoV6CloseHistory } from './renkoV6CloseHistory'

const session = (date: string) => Date.parse(date + 'T09:15:00+05:30') / 1000
const warmup = Array.from({ length: 14 }, (_, i) => ({
  timestamp: session('2026-11-30') + i * 300, high: 105, low: 95, close: 100,
}))
const start = session('2026-12-01')
const candles = [100, 110, 100, 90, 150, 160].map((close, i) => ({
  timestamp: start + i * 300, high: close + 5, low: close - 5, close,
}))

describe('V6 market close history', () => {
  it('uses prior-session ATR, two-brick reversals, and only completed five-minute closes', () => {
    const result = renkoV6CloseHistory([...warmup, ...candles], 'NSE_INDEX', '1D', start + 4 * 300)
    expect(result.map(({ time, open, close }) => [time, open, close])).toEqual([
      [start + 600, 100, 110],
      [start + 1200, 100, 90],
    ])
  })

  it('opens a new segment after missing candles and sorts duplicate history pages', () => {
    const result = renkoV6CloseHistory([
      ...warmup, ...[candles[5], candles[1], candles[0], candles[4], candles[5]],
    ], 'BSE_INDEX', '5D', start + 1800)
    expect(result.map(({ open, close }) => [open, close])).toEqual([[100, 110], [150, 160]])
  })

  it('does not estimate a session before enough ATR history exists', () => {
    expect(renkoV6CloseHistory([...warmup.slice(0, 13), ...candles], 'NSE_INDEX', '1M', start + 1800)).toEqual([])
  })
})
