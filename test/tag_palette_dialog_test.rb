# frozen_string_literal: true
# encoding: UTF-8

require 'minitest/autorun'
require_relative '../rm_helper/ui/tag_palette_dialog'

module Sketchup
  class << self
    attr_accessor :active_model
  end

  class Group; end unless const_defined?(:Group)
  class ComponentInstance; end unless const_defined?(:ComponentInstance)
  class Face; end unless const_defined?(:Face)
end

class TagPaletteDialogTest < Minitest::Test
  class FakeGroup < Sketchup::Group
    attr_reader :name, :persistent_id
    attr_accessor :parent

    def initialize(name, persistent_id)
      @name = name
      @persistent_id = persistent_id
    end

    def valid?
      true
    end
  end

  class FakeModel
    attr_reader :entities
    attr_accessor :selection, :active_path, :path

    def initialize(entities, lookup)
      @entities = entities
      @lookup = lookup
      @selection = []
      @active_path = nil
    end

    def find_entity_by_persistent_id(id)
      @lookup[id]
    end
  end

  FakeService = Struct.new(:roots)

  def setup
    @old_model = Sketchup.active_model
    @root = FakeGroup.new('RM Main', 11)
    @ordinary = FakeGroup.new('Ordinary', 12)
    @nested = FakeGroup.new('RM Nested', 13)
    Sketchup.active_model = FakeModel.new([@root, @ordinary], 11 => @root, 12 => @ordinary, 13 => @nested)
    @dialog = ULOL::RMHelper::UI::TagPaletteDialog.new(FakeService.new, nil)
  end

  def teardown
    Sketchup.active_model = @old_model
  end

  def test_modal_lists_and_accepts_any_top_level_group_without_rm_check
    options = @dialog.send(:root_options)

    assert_equal %w[11 12], options.map { |option| option[:id] }
    refute options.any? { |option| option.key?(:available) }
    assert @dialog.send(:choose_root, '12')
    assert_equal 'Ordinary', @dialog.send(:pinned_label)
    refute @dialog.send(:choose_root, '13')
    assert @dialog.send(:choose_root, '11')
    assert_equal 'RM Main', @dialog.send(:pinned_label)
    assert_equal [@root], @dialog.instance_variable_get(:@service).roots
    assert options.none? { |option| option[:selected] }
    assert @dialog.send(:root_options).first[:selected]
  end

  def test_default_palette_group_follows_model_filename
    Sketchup.active_model.path = 'C:\\models\\U_SB_260930_station.skp'
    assert_equal '지하철', @dialog.send(:default_palette_group)

    Sketchup.active_model.path = 'C:\\models\\U_SB_26093_station.skp'
    assert_nil @dialog.send(:default_palette_group)

    Sketchup.active_model.path = 'C:\\models\\P_AB_260930_library.skp'
    assert_equal '공공기관', @dialog.send(:default_palette_group)
  end

  def test_multiple_selected_groups_show_count_and_each_full_path
    model = Sketchup.active_model
    a = FakeGroup.new('a', 21)
    b = FakeGroup.new('b', 22)
    c = FakeGroup.new('c', 23)
    d = FakeGroup.new('d', 24)
    e = FakeGroup.new('e', 25)
    f = FakeGroup.new('f', 26)
    g = FakeGroup.new('g', 27)
    definition_a = Struct.new(:instances).new([a])
    definition_b = Struct.new(:instances).new([b])
    definition_f = Struct.new(:instances).new([f])
    a.parent = model
    [b, e, f].each { |item| item.parent = definition_a }
    [c, d].each { |item| item.parent = definition_b }
    g.parent = definition_f
    model.active_path = [a, b]
    model.selection = [c, d, e, g]
    captured = {}
    @dialog.define_singleton_method(:call_dialog) { |fn, payload| captured[fn] = payload }
    helper = ULOL::RMHelper
    previous = helper.method(:tag_palette_root?) if helper.respond_to?(:tag_palette_root?)
    helper.define_singleton_method(:tag_palette_root?) { |_entity| false }

    @dialog.send(:push_selection_info)

    info = captured.fetch('receiveSelectionInfo')
    assert_equal '4개 그룹 선택됨', info[:label]
    assert_equal %w[a/b/c a/b/d a/e a/f/g], info[:paths]
  ensure
    if previous
      helper.define_singleton_method(:tag_palette_root?, previous)
    elsif helper && helper.singleton_methods(false).include?(:tag_palette_root?)
      helper.singleton_class.remove_method(:tag_palette_root?)
    end
  end
end
