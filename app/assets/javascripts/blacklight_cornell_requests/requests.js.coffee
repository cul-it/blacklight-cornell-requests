requests =
  # Initial setup
  onLoad: () ->
    this.bindEventListeners()

  # Event listeners for all requests. Called on page load
  bindEventListeners: () ->
    # Listeners for request button (submit request)
    $('#requests_button').click ->
      this.preventDefault()
      requests.formSetup()

    $('#req').submit ->
      return false

    # Listener for most types of requests
    $('#request-submit').click ->
      $('#request-loading-spinner').removeClass('d-none')
      $('#request-submit').attr('disabled', 'disabled')
      requests.submitForm()
      return false

    # Listener for volume selection
    $('#volume-selection').change ->
      $('#request-loading-spinner').removeClass('d-none')
      requestPath = $(this).data('request-path')
      requests.redirectVolume($(this).val(), requestPath)
      return false

    # Listeners for pickup/copy selection. Bound for all request forms so
    # the submit button doesn't stay disabled after the user corrects a validation error.
    $('#pickup-locations').change ->
      requests.clearValidation()

    $('.copy-select').change ->
      requests.clearValidation()

  # Clear flash message
  clearValidation: () ->
    $('.flash_messages').empty()
    $('#request-submit').removeAttr('disabled')

  # Get initial data for form
  formSetup: () ->
    pathComponents = window.location.pathname.split('/')
    id = pathComponents.pop()
    $.get "/backend/request_item/" + id, (data,status) ->
      $("#requests_button").hide()
      $("#delivery_option").html(data)

  # Submit form via AJAX
  submitForm: () ->
    hu = $('#req').attr('action')
    reqnna = ''
    reqnna = $('form [name="latest-date"]:radio:checked').val()
    if reqnna  == 'undefined-undefined-undefined'
      reqnna = ''
    $.ajax
      type: 'POST',
      data: $('#req').serialize(),
      url:hu,
      success: (data) ->
        $('#request-loading-spinner').addClass('d-none')
        requests.scrollToTop()
        $('.flash_messages').replaceWith(data)

  redirectVolume: (selectedVolume, requestPath) ->
    $.ajax
      url: '/request/volume/set',
      data: { volume: selectedVolume }
      success: (data, textStatus, jqXHR) ->
        redirectPath = requestPath# + '/' + selectedVolume
        window.location = redirectPath

  scrollToTop: () ->
    # Make sure we're at the top of the page so the flash messge is visible
    $('html,body').animate({scrollTop:0},0)

$(document).ready ->
  requests.onLoad()
