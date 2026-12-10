requests =
  # Initial setup
  onLoad: () ->
    this.bindEventListeners()
    this.checkForBD()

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

    # Listener for purchase requests
    $('#purch-request-submit').click ->
      requests.submitPurchaseForm()
      return false

    # ... and for BorrowDirect requests
    $('#bd-request-submit').click ->
      $('#request-loading-spinner').removeClass('d-none')
      requests.submitForm('bd')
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

  # If this is a BorrowDirect request, modify the values in the location select
  # list to use the BorrowDirect location codes instead of CUL codes
  checkForBD: () ->
    if $('form#req.bd-request').length == 1
      options = $('#pickup-locations option')
      options.each (i, element) =>
        bdCode = $(element).data('bd-code')
        # Some options (e.g., faculty office delivery) don't have a corresponding
        # BD code. In those cases, we want to use the original CUL numeric code
        if bdCode
          $(element).val(bdCode)
      $('#pickup-locations').change ->
        $('#bd-request-submit').removeAttr('disabled')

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
  submitForm: (source = '') ->
    hu = $('#req').attr('action')
    reqnna = ''
    reqnna = $('form [name="latest-date"]:radio:checked').val()
    if reqnna  == 'undefined-undefined-undefined'
      reqnna = ''
    $('#bd-request-submit').attr('disabled', 'disabled')
    $.ajax
      type: 'POST',
      data: $('#req').serialize(),
      url:hu,
      success: (data) ->
        $('#request-loading-spinner').addClass('d-none')

        # Ugly special condition wrangling for BorrowDirect messages,
        # which are _mostly_ not treated as ordinary flash messages!
        # support matching "Borrow Direct" or "BorrowDirect"
        match = data.match(/Borrow\s?Direct/gi)
        error = data.match(/error/gi)
        if (source == 'bd' && match)
          $('#request-message-well').html(data)
          if (error)
            $('#bd-request-submit').removeAttr('disabled')
        else
          requests.scrollToTop()
          $('.flash_messages').replaceWith(data)

  # Submit purchase form via AJAX
  # -- nac26 2013-04-10: I see no reason why we need both of these submit functions
  # -- will consult with Matt before refactoring
  submitPurchaseForm: () ->
    hu = $('#req').attr('action')
    $.ajax
      type: 'POST',
      data:
        'name':         $('#reqname').val(),
        'email':        $('#reqemail').val(),
        'status':       $('#reqstatus').val(),
        'title':        $('#reqtitle').val(),
        'author':       $('#reqauthor').val(),
        'series':       $('#reqseries').val(),
        'publication':  $('#reqpublication').val(),
        'identifier':   $('#reqidentifier').val(),
        'comments':     $('#reqcomments').val(),
        'notify':       $('#reqnotify').val(),

        "request_action": $("#request_action").val()
      url: hu,
      dataType: 'json',
      success: (data) ->
        st = data.status
        desc = (st == 'success') ? 'succeeded' : 'failed'
        act_desc = ($("#request_action").val() == 'callslip') ? 'delivery' : $("#request_action").val()
        $('#result').html("Your request for " + act_desc + " has " + desc)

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
