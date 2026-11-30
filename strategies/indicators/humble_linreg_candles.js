// Port of Linear Regression Candles (Humble LinReg Candles) by ugurvu.
// https://www.tradingview.com/script/hMaQO1FX-Linear-Regression-Candles/

export default function ({ registerIndicator, linreg, sma, ema }) {
  const format = { type: 'price', precision: 4, minMove: 0.0001 }

  function candles(key, color) {
    return {
      key, type: 'candlestick', title: 'LinReg Candles', priceFormat: format,
      ohlc: { open: key + 'Open', high: key + 'High', low: key + 'Low', close: key + 'Close' },
      style: {
        upColor: color, downColor: color,
        borderUpColor: color, borderDownColor: color,
        wickUpColor: color, wickDownColor: color,
        priceLineVisible: false, lastValueVisible: false,
      },
    }
  }

  const period = value => Number.isInteger(value) && value >= 1 && value <= 200 ? value : 11
  const finite = value => Number.isFinite(value) ? value : null

  registerIndicator({
    id: 'oa-humble-linreg-candles',
    name: 'Humble LinReg Candles',
    category: 'Trend',
    placement: 'onchart',
    inputs: [
      { key: 'signalLength', type: 'number', label: 'Signal Smoothing', default: 11, min: 1, max: 200, step: 1 },
      { key: 'smaSignal', type: 'boolean', label: 'Simple MA (Signal Line)', default: true },
      { key: 'linReg', type: 'boolean', label: 'Lin Reg', default: true },
      { key: 'linRegLength', type: 'number', label: 'Linear Regression Length', default: 11, min: 1, max: 200, step: 1 },
    ],
    plots: [
      candles('bull', '#4caf50'),
      candles('bear', '#ff5252'),
      { key: 'signal', type: 'line', title: 'Signal', priceFormat: format,
        style: { color: '#ffffff', lineWidth: 1, priceLineVisible: false, lastValueVisible: false } },
    ],
    calc(bars, settings) {
      const length = period(settings.linRegLength)
      const smoothing = period(settings.signalLength)
      const regression = settings.linReg !== false && length > 1
      const columns = ['open', 'high', 'low', 'close'].map(field => {
        const prices = bars.map(bar => bar[field])
        return regression ? linreg(prices, length, 0) : prices
      })
      const warmup = Math.min(bars.length, regression ? length - 1 : 0)
      const closes = columns[3].slice(warmup)
      const average = settings.smaSignal !== false ? sma(closes, smoothing) : ema(closes, smoothing)
      const signal = [...new Array(warmup).fill(null), ...average.map(finite)]
      const keys = ['Open', 'High', 'Low', 'Close']
      const result = { signal }
      for (const side of ['bull', 'bear']) {
        for (const field of keys) result[side + field] = new Array(bars.length).fill(null)
      }
      for (let i = warmup; i < bars.length; i++) {
        const [open, high, low, close] = columns.map(column => column[i])
        if (![open, high, low, close].every(Number.isFinite)) continue
        const side = open < close ? 'bull' : 'bear'
        // TradingView's plotcandle uses the extremes of its four inputs.
        result[side + 'Open'][i] = open
        result[side + 'High'][i] = Math.max(open, high, low, close)
        result[side + 'Low'][i] = Math.min(open, high, low, close)
        result[side + 'Close'][i] = close
      }
      return result
    },
  })
}
