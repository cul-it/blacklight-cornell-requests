const requests = {
  submitting: false,
  completed: false,

  onLoad() {
    this.bindEventListeners()
    this.clearFlash()
  },

  bindEventListeners() {
    const form = document.querySelector('#req')
    const submitButton = document.querySelector('#request-submit')
    const volumeSelect = document.querySelector('#volume-selection')

    // Handle form submission
    form?.addEventListener('submit', (event) => {
      event.preventDefault()
      if (!submitButton || submitButton.disabled || this.submitting || this.completed) return
      this.submitForm(form, submitButton)
    })

    // Handle pickup location or copy selection changes (enable the submit button if not submitting or completed)
    document.querySelectorAll('#pickup-locations, .copy-select').forEach((element) => {
      element.addEventListener('change', () => {
        if (this.submitting || this.completed) return
        document.querySelectorAll('.flash_messages').forEach((flash) => flash.replaceChildren())
        if (submitButton) submitButton.disabled = false
      })
    })

    // Handle volume selection changes (redirect to the selected volume)
    volumeSelect?.addEventListener('change', () => {
      this.redirectVolume(volumeSelect)
    })
  },

  // Submit a request form via AJAX and handle the response
  async submitForm(form, submitButton) {
    this.submitting = true
    submitButton.disabled = true

    // Show the loading spinner while the request is being submitted
    const spinner = form.querySelector('#request-loading-spinner')
    spinner?.classList.remove('d-none')

    try {
      const token = form.querySelector('[name="authenticity_token"]')?.value ||
        document.querySelector('meta[name="csrf-token"]')?.content
      if (!token) throw new Error('Missing CSRF token')

      const response = await fetch(form.action, {
        method: 'POST',
        body: new FormData(form),
        headers: {
          'Accept': 'application/json',
          'X-Requested-With': 'XMLHttpRequest',
          'X-CSRF-Token': token
        }
      })
      if (!response.ok) throw new Error(`Request failed (${response.status})`)
      const data = await response.json()
      if (typeof data.success !== 'boolean') throw new Error('Invalid request response')

      if (data.redirect_url && data.success) {
        this.completed = true
        window.location.assign(data.redirect_url)
      } else {
        if (typeof data.html !== 'string') throw new Error('Missing HTTP request message')
        this.showFlash(data.html)
        this.completed = data.success
        window.scrollTo(0, 0)
      }
    } catch (error) {
      console.error('Request submission failed:', error)
      this.showError('The request could not be confirmed. It may have been submitted; please check before retrying.')
    } finally {
      this.submitting = false
      spinner?.classList.add('d-none')
      if (!this.completed) submitButton.disabled = false
    }
  },

  async redirectVolume(select) {
    const spinner = select.parentElement.querySelector('#request-loading-spinner')
    select.disabled = true
    spinner?.classList.remove('d-none')
    try {
      const params = new URLSearchParams({ volume: select.value })
      const response = await fetch(`/request/volume/set?${params}`, {
        headers: { 'Accept': 'text/javascript', 'X-Requested-With': 'XMLHttpRequest' },
        cache: 'no-store'
      })
      if (!response.ok) throw new Error(`Volume selection failed (${response.status})`)
      window.location.assign(select.dataset.requestPath)
    } catch (error) {
      console.error('Volume selection failed:', error)
      this.showError('The volume could not be selected. Please try again.')
      select.disabled = false
      spinner?.classList.add('d-none')
    }
  },

  clearFlash() {
    document.querySelectorAll('.flash_messages').forEach((flash) => flash.replaceChildren())
  },

  showFlash(html) {
    const flash = document.querySelector('.flash_messages')
    if (!flash) throw new Error('Missing flash message container')
    flash.outerHTML = html
  },

  showError(message) {
    const flash = document.querySelector('.flash_messages')
    if (!flash) {
      window.alert(message)
      return
    }
    flash.textContent = message
    window.scrollTo(0, 0)
  }
};

document.addEventListener('DOMContentLoaded', () => requests.onLoad());
