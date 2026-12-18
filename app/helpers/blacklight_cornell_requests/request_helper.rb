require 'rest-client'
require 'json'
require 'cul/folio/edge'

module BlacklightCornellRequests
  module RequestHelper

  	# Time estimates are now delivered from the model in ranges (e.g., [1, 3])
  	# instead of integers. This function converts the range into a string for display
  	def delivery_estimate_display time_estimate

  		if time_estimate[0] == time_estimate[1]
  			pluralize(time_estimate[0], 'working day')
  		else
  			"#{time_estimate[0]} to #{time_estimate[1]} working days"
  		end

    end
    
    def author_display
      # This is supposed to use Blacklight's show_presenter, but I haven't been able to get it to work
      # in Blacklight 7...
      # show_presenter(@document).field_value 'title_responsibility_display'
      @document['title_responsibility_display'] ? @document['title_responsibility_display'][0] : nil
    end

    # Page heading for the shared FOLIO (hold/recall/page) request form
    def folio_request_heading(request_action, netid)
      case request_action
      when "Hold"
        "Hold request for #{netid}"
      when "Recall"
        "Recall request for #{netid}"
      when "Page"
        "Cornell library to library delivery request for #{netid}"
      end
    end

    # Special program location_ids that should never be offered as a Special
    # Delivery choice, even if the Special Delivery API reports the patron as eligible.
    # 224 (faculty office delivery) is excluded permanently because it has its own dedicated
    # select-list entry. Additional ids can be disabled/re-enabled without a code change via the
    # DISABLE_SPECIAL_PROGRAMS env var (comma-separated location_ids) -- see doc/envkeys.md.
    def disabled_special_program_ids
      ['224'] + ENV['DISABLE_SPECIAL_PROGRAMS'].to_s.split(',').map(&:strip).reject(&:blank?)
    end

    # Return an array of select list option parameters corresponding to the
    # special programs specified in params. Example:
    # "programs"=>[{"location_id"=>250, "name"=>"NYC-CFEM"}]
    def parsed_special_delivery(params)
      return [] unless params['programs'] && params['programs'].length > 0

      params['programs'].reject { |p| disabled_special_program_ids.include?(p['location_id'].to_s) }.sort_by{|p| p['name']}.map do |p|
        formatted_label = "Special Program Delivery: #{p['name']}"
        { :label => formatted_label, :value => p['location_id'] }
      end

    end

    # Provide a list of delivery locations that can be used to build options for a select dropdown
    # Doing it this way to make it easier to mark a default location as selected in HAML....
    def pickup_locations
      # Retrieve a list of service points from FOLIO
      url = "#{ENV['OKAPI_URL']}/service-points?limit=1000"
      begin
        token = CUL::FOLIO::Edge.authenticate(ENV['OKAPI_URL'], ENV['OKAPI_TENANT'], ENV['OKAPI_USER'], ENV['OKAPI_PW'])[:token]
        headers = {
          'X-Okapi-Tenant' => ENV['OKAPI_TENANT'],
          'x-okapi-token' => token,
          :accept => 'application/json',
        }
        response = RestClient.get(url, headers)
        if response.code == 200
          points = JSON.parse(response.body)['servicepoints']
          points.sort_by! { |p| p['discoveryDisplayName'] }
          # As per discussion with Andy Horbal (1/12/22), the criteria to display a service
          # point to the user as a pickup location are:
          #   1. pickupLocation == true
          #   2. discoveryDisplayName != 'Staff Use Only' (used to indicate internal SPs for request routing)
          #   3. discoveryDisplayName doesn't start with 'Special Program Delivery'
          # New for March 2026 as per Tom Trutt: exclude new Weill service points from our display.
          #   4. code doesn't include 'weill'
          points.select! do |p|
            p['pickupLocation'] &&
            p['discoveryDisplayName'] != 'Staff Use Only' &&
            !(p['discoveryDisplayName'] =~ /^Special Program Delivery/) &&
            !(p['code'] =~ /weill/)
          end

          return points.map do |p|
            {
              name: p['discoveryDisplayName'],
              id: p['id']
            }
          end
        end
        []
      rescue RestClient::ExceptionWithResponse => err
        Rails.logger.debug "Requests: Couldn't retrieve list of service points (#{err})"
        return []
      end
    end

  end
end
