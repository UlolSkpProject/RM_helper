# frozen_string_literal: true
# encoding: UTF-8

require 'minitest/autorun'
require_relative '../rm_helper/material_service'

module Sketchup
  class << self
    attr_accessor :active_model
  end

  class Face
    attr_accessor :material, :back_material

    def initialize(material = nil, back_material = nil)
      @material = material
      @back_material = back_material
    end

    def valid?
      true
    end
  end

  class Group
    attr_accessor :material
    attr_reader :entities

    def initialize(entities = [])
      @entities = entities
      @material = :inherited_material
    end

    def valid?
      true
    end
  end

  class ComponentInstance
    attr_accessor :material
    attr_reader :definition

    Definition = Struct.new(:entities)

    def initialize(entities = [])
      @definition = Definition.new(entities)
      @material = :inherited_material
    end

    def valid?
      true
    end
  end
end

class MaterialServiceTest < Minitest::Test
  class FakeModel
    attr_accessor :selection

    def initialize(selection)
      @selection = selection
    end

    def start_operation(*); end
    def commit_operation; end
  end

  class StubMaterialService < ULOL::RMHelper::MaterialService
    private

    def material_for(_entry, face_key, _face)
      face_key == :frontface ? :front_material : :back_material
    end
  end

  def setup
    @service = ULOL::RMHelper::MaterialService.new(nil)
  end

  def test_paint_face_overwrites_existing_front_and_back_materials
    face = Sketchup::Face.new(:old_front, :old_back)

    @service.send(:paint_face, face, frontface: :new_front, backface: :new_back)

    assert_equal :new_front, face.material
    assert_equal :new_back, face.back_material
  end

  def test_paint_face_overwrites_existing_materials_with_default
    face = Sketchup::Face.new(:old_front, :old_back)

    @service.send(:paint_face, face, frontface: nil, backface: nil)

    assert_nil face.material
    assert_nil face.back_material
  end

  def test_materials_for_uses_front_material_for_both_sides_without_backface
    entry = { faces: { frontface: { material_name: 'front' } } }
    service = StubMaterialService.new(nil)

    materials = service.send(:materials_for, entry)

    assert_equal :front_material, materials[:frontface]
    assert_equal :front_material, materials[:backface]
  end

  def test_non_solid_container_and_all_nested_faces_are_painted
    direct_face = Sketchup::Face.new(:old_front, :old_back)
    nested_face = Sketchup::Face.new(:old_front, :old_back)
    nested_group = Sketchup::Group.new([nested_face])
    root = Sketchup::Group.new([direct_face, nested_group])
    materials = { frontface: :new_front, backface: :new_back }

    targets = @service.send(:paint_targets_for, [root])
    count = targets.sum { |target| @service.send(:paint_entity, target, materials) }

    assert_equal 2, count
    assert_nil root.material
    assert_nil nested_group.material
    [direct_face, nested_face].each do |face|
      assert_equal :new_front, face.material
      assert_equal :new_back, face.back_material
    end
  end

  def test_clear_selection_recursively_clears_non_solid_groups_and_both_face_sides
    direct_face = Sketchup::Face.new(:front, :back)
    nested_face = Sketchup::Face.new(:front, :back)
    nested_group = Sketchup::Group.new([nested_face])
    root = Sketchup::Group.new([direct_face, nested_group])
    Sketchup.active_model = FakeModel.new([root])

    result = @service.clear_selection

    assert result[:ok]
    assert_nil root.material
    assert_nil nested_group.material
    [direct_face, nested_face].each do |face|
      assert_nil face.material
      assert_nil face.back_material
    end
  end

  def test_direct_apply_and_clear_reject_selected_rm_root
    root = Sketchup::Group.new([Sketchup::Face.new(:front, :back)])
    Sketchup.active_model = FakeModel.new([root])
    helper = ULOL::RMHelper
    previous = helper.method(:tag_palette_root?) if helper.respond_to?(:tag_palette_root?)
    helper.define_singleton_method(:tag_palette_root?) { |entity| entity.equal?(root) }

    refute @service.apply('Palette', 'Entry')[:ok]
    refute @service.clear_selection[:ok]
    assert_equal :front, root.entities.first.material
    assert_equal :back, root.entities.first.back_material
  ensure
    if previous
      helper.define_singleton_method(:tag_palette_root?, previous)
    else
      helper.singleton_class.remove_method(:tag_palette_root?) if helper.singleton_methods(false).include?(:tag_palette_root?)
    end
  end

  def test_clear_selection_recurses_into_component_instances
    face = Sketchup::Face.new(:front, :back)
    component = Sketchup::ComponentInstance.new([Sketchup::Group.new([face])])
    Sketchup.active_model = FakeModel.new([component])

    result = @service.clear_selection

    assert result[:ok]
    assert_nil component.material
    assert_nil component.definition.entities.first.material
    assert_nil face.material
    assert_nil face.back_material
  end
end
