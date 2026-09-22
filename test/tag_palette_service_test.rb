# frozen_string_literal: true
# encoding: UTF-8

require 'json'
require 'minitest/autorun'
require_relative '../rm_helper/tag_palette_service'

module Sketchup
  class << self
    attr_accessor :active_model
  end
end

class TagPaletteServiceTest < Minitest::Test
  class FakeModel
    attr_reader :attributes, :operations
    attr_accessor :selection

    def initialize(attributes = {})
      @attributes = attributes
      @entities_by_id = {}
      @operations = []
      @selection = []
    end

    def get_attribute(section, key, default)
      @attributes.fetch([section, key], default)
    end

    def set_attribute(section, key, value)
      @attributes[[section, key]] = value
    end

    def add_entity(id, entity)
      @entities_by_id[id] = entity
    end

    def find_entity_by_persistent_id(id)
      @entities_by_id[id]
    end

    def start_operation(name, _transparent)
      @operations << name
    end

    def commit_operation
      @operations << :committed
    end
  end

  FakeLayer = Struct.new(:name)
  FakeEntity = Struct.new(:name, :layer, :persistent_id)

  class FakeMaterialService
    attr_reader :calls

    def initialize
      @calls = []
    end

    def apply_to_entities(group_name, entry_name, entities, operation_name:)
      @calls << [group_name, entry_name, entities, operation_name]
      { ok: true, face_count: 2 }
    end
  end

  def setup
    mappings = {
      'Public' => { 'RM/LOBBY/Lobby' => 'Lobby' },
      'Subway' => { 'RM/PLATFORM/Platform' => 'Platform' }
    }
    @model = FakeModel.new(
      [ULOL::RMHelper::TagPaletteService::DEFAULTS_SECTION,
       ULOL::RMHelper::TagPaletteService::MAPPINGS_KEY] => JSON.generate(mappings)
    )
    Sketchup.active_model = @model
    @service = ULOL::RMHelper::TagPaletteService.new(nil, nil)
  end

  def test_reset_mappings_only_removes_the_selected_palette
    result = @service.reset_mappings('palette_group' => 'Public')

    assert result[:ok]
    assert_equal(
      { 'Subway' => { 'RM/PLATFORM/Platform' => 'Platform' } },
      saved_mappings
    )
  end

  def test_reset_mappings_requires_a_palette
    result = @service.reset_mappings('palette_group' => '')

    refute result[:ok]
    assert_equal 2, saved_mappings.length
  end

  def test_pinned_roots_are_not_replaced_by_current_selection
    pinned = Object.new
    current = Object.new
    @service.roots = [pinned]
    @model.selection = [current]
    @service.define_singleton_method(:collect_root_rows) { |root| [root] }

    assert_equal [pinned], @service.send(:collect_rows)
  end

  def test_match_keys_remove_the_floor_prefix
    keys = @service.send(:match_keys, minor_name: 'B2 문', floor_name: 'B2')

    assert_includes keys, '문'
    refute_includes keys, 'B2문'
  end

  def test_match_keys_do_not_remove_a_partial_floor_prefix
    keys = @service.send(:match_keys, minor_name: 'B20 문', floor_name: 'B2')

    assert_includes keys, 'B20문'
  end

  def test_rows_with_the_same_space_and_tag_code_merge_across_floors
    rows = [
      row('B2', 'B2 문 RM', 'B02B02_RM_DR', 2),
      row('1F', '1F 문 RM', 'F01F01_RM_DR', 1),
      row('B1', 'B1 문 RM', 'B01B01_RM_DR', 3),
      row('2F', '2F 문 RM', 'F02F02_RM_DR', 4)
    ]

    grouped = @service.send(:group_rows, rows)

    assert_equal 1, grouped.length
    assert_equal '문', grouped.first[:minor_name]
    assert_equal 'RM/DR/문', grouped.first[:mapping_key]
    assert_equal %w[F1 F2 B1 B2], grouped.first[:floors]
    assert_equal [2, 1, 3, 4], grouped.first[:entity_ids]
  end

  def test_payload_matches_one_space_row_for_multiple_floors
    rows = [
      row('B1', 'B1 문 RM', 'B01B01_RM_DR', 1),
      row('B2', 'B2 문 RM', 'B02B02_RM_DR', 2)
    ]
    catalog = Struct.new(:payload).new({ groups: [{ name: 'Public', entries: [{ name: '문' }] }] })
    service = ULOL::RMHelper::TagPaletteService.new(catalog, nil)
    service.define_singleton_method(:collect_rows) { rows }

    payload = service.payload

    assert payload[:ok]
    assert_equal 1, payload[:rows].length
    assert_equal [1, 2], payload[:rows].first[:entity_ids]
    assert_equal({ entry_name: '문', source: 'auto' }, payload[:rows].first[:matches]['Public'])
  end

  def test_same_name_with_different_tag_code_stays_separate
    rows = [
      row('B1', 'B1 기타공간 RM', 'B01B01_IP_RM_23', 1),
      row('B2', 'B2 기타공간 RM', 'B02B02_ET_RM_01', 2)
    ]

    grouped = @service.send(:group_rows, rows)

    assert_equal 2, grouped.length
    assert_equal ['IP/RM_23', 'ET/RM_01'], grouped.map { |item| [item[:major_code], item[:minor_code]].join('/') }
  end

  def test_one_assignment_applies_to_every_entity_in_the_space
    material_service = FakeMaterialService.new
    service = ULOL::RMHelper::TagPaletteService.new(nil, material_service)
    first = Object.new
    second = Object.new
    @model.add_entity(1, first)
    @model.add_entity(2, second)

    result = service.apply_assignments(
      'palette_group' => 'Public',
      'assignments' => [{ 'entity_ids' => [1, 2], 'entry_name' => 'Door', 'mapping_key' => 'RM/DR/Door' }]
    )

    assert result[:ok]
    assert_equal 2, material_service.calls.length
    assert_equal [first, second], material_service.calls.map { |call| call[2].first }
    assert_equal 'Door', saved_mappings.dig('Public', 'RM/DR/Door')
    assert_equal 'Apply RM Palette by Tag', @model.operations.first
    assert_equal :committed, @model.operations.last
  end

  def test_apply_progress_counts_every_attempted_entity_including_skips
    material_service = FakeMaterialService.new
    service = ULOL::RMHelper::TagPaletteService.new(nil, material_service)
    @model.add_entity(1, Object.new)
    @model.add_entity(2, Object.new)
    progress = []

    result = service.apply_assignments(
      'palette_group' => 'Public',
      'assignments' => [{ 'entity_ids' => [1, 99, 2], 'entry_name' => 'Door', 'mapping_key' => 'RM/DR/Door' }]
    ) { |completed, total| progress << [completed, total] }

    assert result[:ok]
    assert_equal [[1, 3], [2, 3], [3, 3]], progress
    assert_equal 2, material_service.calls.length
  end

  def test_consistent_legacy_floor_mappings_are_reused
    rows = @service.send(:group_rows, [
      row('B1', 'B1 문 RM', 'B01B01_RM_DR', 1),
      row('B2', 'B2 문 RM', 'B02B02_RM_DR', 2)
    ])
    @model.set_attribute(
      ULOL::RMHelper::TagPaletteService::DEFAULTS_SECTION,
      ULOL::RMHelper::TagPaletteService::MAPPINGS_KEY,
      JSON.generate('Public' => { 'RM/DR/B1문' => 'Door', 'RM/DR/B2문' => 'Door' })
    )

    match = @service.send(:match_for, rows.first, 'Public', [{ name: 'Door' }], saved_mappings)

    assert_equal({ entry_name: 'Door', source: 'saved' }, match)
  end

  private

  def row(floor, name, tag, id)
    entity = FakeEntity.new(name, FakeLayer.new(tag), id)
    @service.send(:row_for, 'RM', floor, entity)
  end

  def saved_mappings
    text = @model.get_attribute(
      ULOL::RMHelper::TagPaletteService::DEFAULTS_SECTION,
      ULOL::RMHelper::TagPaletteService::MAPPINGS_KEY,
      '{}'
    )
    JSON.parse(text)
  end
end
