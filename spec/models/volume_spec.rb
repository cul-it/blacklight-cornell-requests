require 'rails_helper'

RSpec.describe BlacklightCornellRequests::Volume do
  let(:item1) { double(enum_parts: { enum: 'v.1', chron: 'Spring', year: '2020' }, rare: false) }
  let(:item2) { double(enum_parts: { enum: 'v.1', chron: 'Spring', year: '2020' }, rare: false) }
  let(:item3) { double(enum_parts: { enum: 'v.2', chron: 'Fall', year: '2021' }, rare: false) }

  describe '.volumes' do
    it 'groups items by volume and returns unique volumes' do
      volumes = described_class.volumes([item1, item2, item3])
      expect(volumes.size).to eq(2)
      expect(volumes.map(&:enumeration)).to contain_exactly('v.1 - Spring - 2020', 'v.2 - Fall - 2021')
      expect(volumes.find { |v| v.enum == 'v.1' }.items).to include(item1, item2)
      expect(volumes.find { |v| v.enum == 'v.2' }.items).to include(item3)
    end

    it 'excludes rare items' do
      rare_item = double(enum_parts: { enum: 'v.3', chron: 'Winter', year: '2022' }, rare: true)

      expect(described_class.volumes([rare_item])).to be_empty
    end

    it 'sorts by enum, chron, and year' do
      items = [
        double(enum_parts: { enum: 'v.164', chron: 'Aug.-Dec./Jan.', year: '2015/2016' }, rare: false),
        double(enum_parts: { enum: 'v.93', chron: 'Mar.', year: '1980' }, rare: false),
        double(enum_parts: { enum: 'v.93', chron: 'Feb.', year: '1980' }, rare: false),
        double(enum_parts: { enum: 'v.94', chron: 'Jul.', year: '1980' }, rare: false)
      ]

      expect(described_class.volumes(items).map(&:enumeration)).to eq([
        'v.93 - Feb. - 1980',
        'v.93 - Mar. - 1980',
        'v.94 - Jul. - 1980',
        'v.164 - Aug.-Dec./Jan. - 2015/2016'
      ])
    end

    it 'recognizes full and abbreviated month names within the same volume' do
      months = ['June', 'JANUARY', 'Sept.', 'May', 'February', 'April', 'March',
                'Dec.', 'July', 'October', 'August', 'November']
      items = months.map do |month|
        double(enum_parts: { enum: 'v.1', chron: month, year: '2020' }, rare: false)
      end

      expect(described_class.volumes(items).map(&:chron)).to eq([
        'JANUARY', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'Sept.', 'October', 'November', 'Dec.'
      ])
    end

    it 'orders chronology by the first stated year and month in a range' do
      dates = ['1980:Feb.', '1979:Aug.-Dec./1980:Jan.', '1979:Feb.', '1980:Jan.']
      items = dates.map do |date|
        double(enum_parts: { enum: 'v.1', chron: date, year: nil }, rare: false)
      end

      expect(described_class.volumes(items).map(&:chron)).to eq([
        '1979:Feb.', '1979:Aug.-Dec./1980:Jan.', '1980:Jan.', '1980:Feb.'
      ])
    end

    it 'uses the year field when chronology contains only a month' do
      parts = [
        { enum: 'v.1', chron: 'January', year: '1980' },
        { enum: 'v.1', chron: 'December', year: '1979' },
        { enum: 'v.1', chron: 'November', year: '1979' }
      ]
      items = parts.map { |fields| double(enum_parts: fields, rare: false) }

      expect(described_class.volumes(items).map(&:state)).to eq([
        ['v.1', 'November', '1979'],
        ['v.1', 'December', '1979'],
        ['v.1', 'January', '1980']
      ])
    end

    it 'retains year range endpoints as tie-breakers' do
      years = ['2020/22', '2020/21', '2020']
      items = years.map do |year|
        double(enum_parts: { enum: 'v.1', chron: nil, year: year }, rare: false)
      end

      expect(described_class.volumes(items).map(&:year)).to eq(['2020', '2020/21', '2020/22'])
    end

    it 'keeps enumeration ahead of chronology when volume numbering restarts' do
      items = [
        double(enum_parts: { enum: 'v.2', chron: 'January', year: '1979' }, rare: false),
        double(enum_parts: { enum: 'v.1', chron: 'January', year: '1980' }, rare: false)
      ]

      expect(described_class.volumes(items).map(&:enum)).to eq(['v.1', 'v.2'])
    end

    it 'falls back to natural text ordering for unrecognized chronology' do
      labels = ['Supplement 10', nil, 'Supplement 2']
      items = labels.map do |label|
        double(enum_parts: { enum: 'v.1', chron: label, year: nil }, rare: false)
      end

      expect(described_class.volumes(items).map(&:chron)).to eq([nil, 'Supplement 2', 'Supplement 10'])
    end

    it 'keeps space-separated numbers distinct when sorting' do
      enums = ['v.227', 'v.228', 'v.84 1910:July- Oct.']
      items = enums.map do |enum|
        double(enum_parts: { enum: enum, chron: nil, year: nil }, rare: false)
      end

      expect(described_class.volumes(items).map(&:enum)).to eq([
        'v.84 1910:July- Oct.', 'v.227', 'v.228'
      ])
    end

    it 'ignores spacing in sort keys without changing the volume fields' do
      parts = [
        { enum: 'v. 34', chron: '1886:May-Oct.', year: nil },
        { enum: 'v. 49', chron: '1893/94', year: nil },
        { enum: 'v. 81:July -Oct.', chron: nil, year: '1909' },
        { enum: 'v.1', chron: '1869:Nov./1870:Apr.', year: nil },
        { enum: 'v.1-4', chron: '1869-1871', year: nil },
        { enum: 'v.2', chron: '1870:May-Nov.', year: nil },
        { enum: 'v.81:Apr.-June', chron: nil, year: '1909' }
      ]
      items = parts.map { |fields| double(enum_parts: fields, rare: false) }

      volumes = described_class.volumes(items)

      expect(volumes.map(&:state)).to eq(
        [3, 4, 5, 0, 1, 6, 2].map { |index| parts[index].values_at(:enum, :chron, :year) }
      )
    end
  end

  describe '.volume_from_params' do
    it 'parses a param string and returns a Volume' do
      v = described_class.volume_from_params('|v.3|Winter|2022|')
      expect(v.enum).to eq('v.3')
      expect(v.chron).to eq('Winter')
      expect(v.year).to eq('2022')
    end

    it 'returns nil for invalid param string' do
      expect(described_class.volume_from_params('invalid')).to be_nil
    end
  end

  describe '#enumeration' do
    it 'concatenates enum, chron, and year' do
      v = described_class.new('v.4', 'Summer', '2023')
      expect(v.enumeration).to eq('v.4 - Summer - 2023')
    end

    it 'handles missing fields gracefully' do
      v = described_class.new('v.5', nil, '2024')
      expect(v.enumeration).to eq('v.5 - 2024')
    end
  end

  describe '#select_option' do
    it 'returns a formatted select string' do
      v = described_class.new('v.6', 'Autumn', '2025')
      expect(v.select_option).to eq('|v.6|Autumn|2025|')
    end
  end

  describe '#add_item and #remove_item' do
    it 'adds and removes items from the volume' do
      v = described_class.new('v.7', 'Spring', '2026')
      v.add_item('itemA')
      expect(v.items).to include('itemA')
      v.remove_item('itemA')
      expect(v.items).not_to include('itemA')
    end
  end

  describe '#==' do
    it 'compares volumes by state' do
      v1 = described_class.new('v.8', 'Winter', '2027')
      v2 = described_class.new('v.8', 'Winter', '2027')
      v3 = described_class.new('v.9', 'Winter', '2027')
      expect(v1).to eq(v2)
      expect(v1).not_to eq(v3)
    end
  end

  describe '#eql? and #hash' do
    it 'supports hash-based equality' do
      v1 = described_class.new('v.10', 'Spring', '2028')
      v2 = described_class.new('v.10', 'Spring', '2028')
      hash = { v1 => 'foo' }
      expect(hash[v2]).to eq('foo')
    end
  end
end