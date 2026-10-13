# frozen_string_literal: true
# encoding: UTF-8

require 'json'
require 'minitest/autorun'
require_relative '../rm_helper/material_catalog'

class MaterialCatalogTest < Minitest::Test
  def test_generates_material_name_from_group_and_space
    entry = normalize(
      'name' => '의무실',
      'code' => 'FirstAidRoom',
      'frontface' => face([188, 143, 143], '0119_장미빛갈색')
    )

    assert_equal 'RM_PUB_FirstAidRoom', entry.dig(:faces, :frontface, :material_name)
  end

  def test_distinguishes_front_and_back_materials
    entry = normalize(
      'name' => '창문',
      'code' => 'Window',
      'frontface' => face([218, 112, 214], '0120_연보라'),
      'backface' => face([255, 228, 196], '0012_비스크색')
    )

    assert_equal 'RM_PUB_Window_front', entry.dig(:faces, :frontface, :material_name)
    assert_equal 'RM_PUB_Window_back', entry.dig(:faces, :backface, :material_name)
  end

  def test_preserves_default_material_marker
    entry = normalize(
      'name' => '기본 공간',
      'code' => 'DefaultSpace',
      'frontface' => face([255, 255, 255], '기본재질')
    )

    assert_equal '기본재질', entry.dig(:faces, :frontface, :material_name)
  end

  def test_all_bundled_materials_follow_the_generated_naming_rule
    data_dir = File.expand_path('../rm_helper/data', __dir__)
    catalog = ULOL::RMHelper::MaterialCatalog.load(data_dir)

    catalog.groups.each_value do |entries|
      entries.each do |entry|
        material_faces = entry[:faces].reject do |_face_key, face_data|
          ULOL::RMHelper::MaterialCatalog.default_material_name?(face_data[:material_name])
        end

        material_faces.each do |face_key, face_data|
          expected = "RM_#{entry[:group_code]}_#{entry[:code]}"
          if material_faces.length > 1
            expected = "#{expected}_#{face_key == :frontface ? 'front' : 'back'}"
          end

          assert_equal expected, face_data[:material_name]
        end
      end
    end
  end

  def test_bundled_material_names_are_unique_ascii_identifiers
    data_dir = File.expand_path('../rm_helper/data', __dir__)
    catalog = ULOL::RMHelper::MaterialCatalog.load(data_dir)
    names = catalog.groups.values.flatten.flat_map do |entry|
      entry[:faces].values.filter_map do |face_data|
        name = face_data[:material_name]
        name unless ULOL::RMHelper::MaterialCatalog.default_material_name?(name)
      end
    end

    assert_equal names.uniq.sort, names.sort
    names.each do |name|
      assert_match(/\ARM_(?:PUB|SUB)_[A-Z][A-Za-z0-9]*(?:_(?:front|back))?\z/, name)
    end
  end

  def test_rejects_invalid_entry_code
    error = assert_raises(ArgumentError) do
      normalize(
        'name' => '의무실',
        'code' => 'first_aid_room',
        'frontface' => face([188, 143, 143], '0119_장미빛갈색')
      )
    end

    assert_includes error.message, '의무실의 code'
  end

  private

  def normalize(entry)
    ULOL::RMHelper::MaterialCatalog.normalize_entries(
      [entry],
      'catalog.json',
      '공공기관',
      'PUB'
    ).first
  end

  def face(rgb, material)
    { 'rgb' => rgb, 'material' => material }
  end
end
