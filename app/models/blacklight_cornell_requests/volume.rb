module BlacklightCornellRequests
  class Volume
    attr_reader :items, :enum, :chron, :year

    ####### Class methods #######

    # Group items into volumes, sorted by enumeration, then starting date.
    def self.volumes(items)
      return_volumes = {}

      items.each do |i|
        # Rare items shouldn't be requestable through volume selection and regular request methods. (Should be available through Aeon instead.)
        next if i.respond_to?(:rare) && i.rare

        enum_parts = i.enum_parts
        v = Volume.new(enum_parts[:enum], enum_parts[:chron], enum_parts[:year], [i])
        # Keep volumes unique. If a volume already exists, just add the item to its items array.
        if return_volumes[v.enumeration]
          return_volumes[v.enumeration].items << i
        else
          return_volumes[v.enumeration] = v
        end
      end

      volumes = return_volumes.values.sort_by do |volume|
        [
          natural_sort_key(volume.enum),
          chron_sort_key(volume.chron, volume.year),
          year_sort_key(volume.year)
        ]
      end

      Rails.logger.debug "mjc12test5: returning volumes #{volumes}"
      volumes
    end

    def self.natural_sort_key(value)
      # Pad numbers before removing whitespace so "84 1910" does not become 841910.
      value.to_s.downcase.gsub(/(\d+)/) { |number| format('%020d', number.to_i) }.gsub(/[[:space:]]/, '')
    end

    def self.chron_sort_key(value, year = nil)
      chron = value.to_s.downcase
      month_names = {
        'jan' => 1, 'feb' => 2, 'mar' => 3, 'apr' => 4,
        'may' => 5, 'jun' => 6, 'jul' => 7, 'aug' => 8,
        'sep' => 9, 'oct' => 10, 'nov' => 11, 'dec' => 12
      }
      month = chron[/
        (?<![[:alpha:]])
        (?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|
           jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)
        (?![[:alpha:]])
      /x]
      # Use the first stated date, not the earliest month appearing anywhere in a range.
      start_year = chron[/(?<!\d)\d{4}(?!\d)/] || year.to_s[/(?<!\d)\d{4}(?!\d)/]
      month_index = month ? month_names.fetch(month[0, 3]) : 99
      [natural_sort_key(start_year), month_index, natural_sort_key(value)]
    end

    def self.year_sort_key(value)
      year = value.to_s[/(?<!\d)\d{4}(?!\d)/]
      [natural_sort_key(year), natural_sort_key(value)]
    end

    # Make a new volume from a parameter string of the form |enum|chron|year|
    def self.volume_from_params(param_string)
      rx = /\|(.*?)\|(.*?)\|(.*?)\|/.match(param_string)
      rx && Volume.new(rx[1], rx[2], rx[3])
    end

    #############################

    def initialize(enum, chron, year, items = [])
      @enum = enum
      @chron = chron
      @year = year
      @items = items
    end

    # Enumeration is the single-string concatenation of three fields
    # from the item record: chron, enum, and year
    def enumeration
      [@enum, @chron, @year].compact.join(' - ')
    end

    # Return a formatted object that can be used as an option in a select list
    def select_option
      "|#{@enum}|#{@chron}|#{@year}|"
    end

    def add_item(item_id)
      @items << item_id
    end

    def remove_item(item_id)
      @items.delete(item_id)
    end

    # Following suggestion from https://stackoverflow.com/questions/1931604/whats-the-right-way-to-implement-equality-in-ruby
    def ==(other)
      other.class == self.class && other.state == state
    end

    def eql?(other)
      other.class == self.class && other.state == state
    end

    def state
      [@enum, @chron, @year]
    end

    def hash
      state.hash
    end
  end
end
