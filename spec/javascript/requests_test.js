const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const test = require('node:test')
const vm = require('node:vm')

const source = fs.readFileSync(
  path.join(__dirname, '../../app/assets/javascripts/blacklight_cornell_requests/requests.js'),
  'utf8'
)

function element() {
  const handlers = {}
  const classes = new Set(['d-none'])
  return {
    handlers,
    disabled: false,
    classList: {
      add: (value) => classes.add(value),
      remove: (value) => classes.delete(value),
      contains: (value) => classes.has(value)
    },
    addEventListener: (type, handler) => { handlers[type] = handler },
    replaceChildren() { this.textContent = '' }
  }
}

function setup({ form, button, select, spinner, fetch, token = 'csrf-token', flashMessage = '' } = {}) {
  const flash = element()
  flash.textContent = flashMessage
  const documentHandlers = {}
  const redirects = []
  const messages = []
  const pickup = element()
  const document = {
    addEventListener: (type, handler) => { documentHandlers[type] = handler },
    querySelector(selector) {
      return {
        '#req': form,
        '#request-submit': button,
        '#volume-selection[data-request-path]': select,
        '.flash_messages': flash,
        'meta[name="csrf-token"]': token ? { content: token } : null
      }[selector] || null
    },
    querySelectorAll(selector) {
      if (selector === '.flash_messages') return [flash]
      if (selector === '#pickup-locations, .copy-select') return [pickup]
      return []
    }
  }
  if (form) {
    form.action = '/request/folio/123'
    form.querySelector = (selector) => ({
      '#request-submit': button,
      '#request-loading-spinner': spinner
    }[selector] || null)
    form.querySelectorAll = (selector) => selector === '#pickup-locations, .copy-select' ? [pickup] : []
  }
  if (select) {
    select.parentElement = { querySelector: () => spinner }
    select.dataset = { requestPath: '/request/123' }
  }
  const window = {
    location: { assign: (url) => redirects.push(url) },
    alert: (message) => messages.push(message),
    scrollTo() {}
  }
  vm.runInNewContext(source, {
    document, window, fetch, URLSearchParams,
    FormData: class FormData { constructor(value) { this.form = value } },
    console: { error() {} }
  })
  documentHandlers.DOMContentLoaded()
  return { flash, redirects, messages, pickup }
}

const flush = () => new Promise((resolve) => setImmediate(resolve))

test('leaves catalog flashes and unrelated controls untouched', () => {
  const message = 'Search limit exceeded. To view additional results, modify your search using the available filters.'
  const { flash, pickup } = setup({ flashMessage: message })
  assert.equal(flash.textContent, message)
  assert.equal(pickup.handlers.change, undefined)
})

test('preserves server flashes on request forms until a form selection changes', () => {
  const form = element()
  const button = element()
  const { flash, pickup } = setup({ form, button, flashMessage: 'Request notice' })
  assert.equal(flash.textContent, 'Request notice')
  pickup.handlers.change()
  assert.equal(flash.textContent, '')
})

test('submits once with a CSRF token and permits retry after validation errors', async () => {
  const form = element()
  const button = element()
  const spinner = element()
  let resolveFetch
  let count = 0
  let options
  const { flash, pickup } = setup({
    form, button, spinner,
    fetch: (_url, request) => {
      count++
      options = request
      return new Promise((resolve) => { resolveFetch = resolve })
    }
  })
  const event = { preventDefault() {} }
  form.handlers.submit(event)
  form.handlers.submit(event)
  assert.equal(count, 1)
  assert.equal(button.disabled, true)
  assert.equal(spinner.classList.contains('d-none'), false)
  assert.equal(options.headers['X-CSRF-Token'], 'csrf-token')
  assert.equal(options.headers.Accept, 'application/json')
  assert.equal(options.body.form, form)
  pickup.handlers.change()
  assert.equal(button.disabled, true)

  resolveFetch({ ok: true, json: async () => ({ success: false, html: '<div class="flash_messages">Error</div>' }) })
  await flush()
  assert.equal(flash.outerHTML, '<div class="flash_messages">Error</div>')
  assert.equal(button.disabled, false)
  assert.equal(spinner.classList.contains('d-none'), true)
})

test('redirects on FOLIO success without retrying the submission', async () => {
  const form = element()
  const button = element()
  const { redirects } = setup({
    form, button,
    fetch: async () => ({ ok: true, json: async () => ({ success: true, redirect_url: '/catalog/123?flash=success' }) })
  })
  form.handlers.submit({ preventDefault() {} })
  await flush()
  assert.deepEqual(redirects, ['/catalog/123?flash=success'])
  assert.equal(button.disabled, true)
})

test('shows a successful purchase or PDA message and keeps submission disabled', async () => {
  const form = element()
  const button = element()
  const { flash, pickup } = setup({
    form, button,
    fetch: async () => ({ ok: true, json: async () => ({ success: true, html: '<div class="flash_messages">Success</div>' }) })
  })
  form.handlers.submit({ preventDefault() {} })
  await flush()
  assert.equal(flash.outerHTML, '<div class="flash_messages">Success</div>')
  pickup.handlers.change()
  assert.equal(button.disabled, true)
})

test('reports uncertain submission failures and enables manual retry', async () => {
  const form = element()
  const button = element()
  const { flash } = setup({ form, button, fetch: async () => { throw new Error('network error') } })
  form.handlers.submit({ preventDefault() {} })
  await flush()
  assert.match(flash.textContent, /may have been submitted/)
  assert.equal(button.disabled, false)
})

test('reports a missing CSRF token without submitting', async () => {
  const form = element()
  const button = element()
  let called = false
  const { flash } = setup({ form, button, token: null, fetch: () => { called = true } })
  form.handlers.submit({ preventDefault() {} })
  await flush()
  assert.equal(called, false)
  assert.match(flash.textContent, /could not be confirmed/)
  assert.equal(button.disabled, false)
})

test('saves the selected volume before navigating', async () => {
  const select = element()
  const spinner = element()
  select.value = '|v. 1|A&B|2020|'
  let savedUrl
  const { flash, redirects } = setup({
    select, spinner, flashMessage: 'Volume notice',
    fetch: async (url, options) => {
      savedUrl = url
      assert.equal(options.headers.Accept, 'text/javascript')
      return { ok: true }
    }
  })
  assert.equal(flash.textContent, 'Volume notice')
  await select.handlers.change()
  await flush()
  assert.equal(new URLSearchParams(savedUrl.split('?')[1]).get('volume'), select.value)
  assert.deepEqual(redirects, ['/request/123'])
})

test('reports volume selection failures and lets the user retry', async () => {
  const select = element()
  const spinner = element()
  select.value = '|v.1|||'
  const { flash, redirects } = setup({
    select, spinner, fetch: async () => ({ ok: false, status: 500 })
  })
  select.handlers.change()
  await flush()
  assert.match(flash.textContent, /could not be selected/)
  assert.equal(select.disabled, false)
  assert.equal(spinner.classList.contains('d-none'), true)
  assert.deepEqual(redirects, [])
})
