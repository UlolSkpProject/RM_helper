# encoding: UTF-8

module ULOL
  module RMHelper
    class MaterialService
      DEFAULT_FLOOR = { 'kind' => 'ground', 'number' => 1 }.freeze

      def initialize(catalog)
        @catalog = catalog
      end

      def apply(group_name, entry_name, floor = DEFAULT_FLOOR)
        entry = @catalog.find(group_name, entry_name)
        materials = materials_for(entry)

        model = Sketchup.active_model
        selection = model.selection.select { |entity| ULOL::RMHelper.solid_entity?(entity) }
        return { ok: false, message: '선택된 solid 객체가 없습니다.' } if selection.empty?
        return active_path_error if active_path_open?(model)

        model.start_operation('Apply RM Color', true)
        painted = 0
        selection.each do |entity|
          entity.name = solid_name(group_name, entry_name)
          painted += paint_entity(entity, materials)
          moved = organize_entity(entity, entry_name, floor, world_transform_for(entity))
          write_space_attributes(moved || entity, group_name, entry)
        end
        model.commit_operation

        { ok: true, message: "#{entry[:name]} 적용 완료: #{painted}개 Face" }
      rescue StandardError => e
        Sketchup.active_model.abort_operation if Sketchup.active_model
        { ok: false, message: e.message }
      end

      def sync_selection(group_name, floor = DEFAULT_FLOOR)
        model = Sketchup.active_model
        selection = model.selection.to_a
        return { ok: false, message: '선택된 객체가 없습니다.' } if selection.empty?
        return active_path_error if active_path_open?(model)

        candidates = collect_sync_candidates(selection, group_name)
        return { ok: false, message: '선택 내부에서 solid group을 찾지 못했습니다.' } if candidates.empty?

        model.start_operation('Rebuild RM Outliner', true)
        rebuilt = 0
        painted = 0
        skipped = 0

        candidates.each do |candidate|
          entity = candidate[:entity]
          entry = candidate[:entry]
          unless entry && entity_valid?(entity)
            skipped += 1
            next
          end

          entity.name = solid_name(group_name, entry[:name])
          painted += paint_entity(entity, materials_for(entry))
          moved = organize_entity(entity, entry[:name], floor, candidate[:transform])
          write_space_attributes(moved || entity, group_name, entry)
          rebuilt += 1
        end
        model.commit_operation

        return { ok: false, message: '팔레트와 일치하는 solid group이 없습니다.' } if rebuilt.zero?

        { ok: true, message: "outliner 재구성 완료: #{rebuilt}개 solid, #{painted}개 Face, 건너뜀 #{skipped}개" }
      rescue StandardError => e
        Sketchup.active_model.abort_operation if Sketchup.active_model
        { ok: false, message: e.message }
      end

      def clear_selection
        model = Sketchup.active_model
        selection = model.selection.select { |entity| ULOL::RMHelper.solid_entity?(entity) }
        return { ok: false, message: '선택된 solid 객체가 없습니다.' } if selection.empty?

        model.start_operation('Clear RM Color', true)
        cleared = selection.sum { |entity| clear_entity(entity) }
        model.commit_operation

        { ok: true, message: "재질 제거 완료: #{cleared}개 Face" }
      rescue StandardError => e
        Sketchup.active_model.abort_operation if Sketchup.active_model
        { ok: false, message: e.message }
      end

      def material_for(entry, face_key, face)
        return nil if default_material?(face)

        model = Sketchup.active_model
        materials = model.materials
        material_name = sketchup_material_name(entry, face_key, face)
        material = materials[material_name] || materials.add(material_name)
        material.color = Sketchup::Color.new(face[:red], face[:green], face[:blue])
        material
      end

      private

      def materials_for(entry)
        entry[:faces].each_with_object({}) do |(face_key, face), memo|
          memo[face_key] = material_for(entry, face_key, face)
        end
      end

      def sketchup_material_name(_entry, _face_key, face)
        face[:material_name].to_s.strip
      end

      def default_material?(face)
        name = face[:material_name].to_s.strip
        name.empty? || name == '기본재질'
      end

      def solid_name(group_name, entry_name)
        "#{group_name}_#{entry_name}_RM"
      end

      def normalize_floor(floor)
        floor = {} unless floor.is_a?(Hash)
        kind = (floor[:kind] || floor['kind']).to_s
        number = (floor[:number] || floor['number']).to_i
        number = 1 if number <= 0
        kind = kind == 'basement' ? 'basement' : 'ground'
        { kind: kind, number: number, label: kind == 'basement' ? '지하' : '지상' }
      end

      def floor_name(floor)
        floor = normalize_floor(floor)
        "#{floor[:label]} #{floor[:number]}층 RM"
      end

      def active_path_open?(model)
        path = model.active_path if model.respond_to?(:active_path)
        path && !path.empty?
      rescue StandardError
        false
      end

      def active_path_error
        {
          ok: false,
          message: 'RM outliner 구조는 최상위 모델 컨텍스트에서만 만들 수 있습니다. 그룹/컴포넌트 편집 모드에서 빠져나온 뒤 다시 실행해 주세요.'
        }
      end

      def paint_entity(entity, materials)
        if entity.is_a?(Sketchup::Face)
          paint_face(entity, materials)
          return 1
        end

        count = 0
        entity.material = materials[:frontface] if entity.respond_to?(:material=) && materials.key?(:frontface)

        child_entities = child_entities_for(entity)
        child_entities&.each { |child| count += paint_entity(child, materials) }
        count
      end

      def paint_face(face, materials)
        face.material = materials[:frontface] if materials.key?(:frontface)
        face.back_material = materials[:backface] if materials.key?(:backface)
      end

      def clear_entity(entity)
        delete_rm_helper_attributes(entity)

        if entity.is_a?(Sketchup::Face)
          entity.material = nil
          entity.back_material = nil
          return 1
        end

        entity.material = nil if entity.respond_to?(:material=)

        count = 0
        child_entities_for(entity)&.each { |child| count += clear_entity(child) }
        count
      end

      def delete_rm_helper_attributes(entity)
        [
          ULOL::RMHelper::RM_HELPER_SPACE_TYPE_KEY,
          ULOL::RMHelper::RM_HELPER_GROUP_KEY,
          ULOL::RMHelper::RM_HELPER_ENTRY_KEY
        ].each do |key|
          rm_dict_names.each do |dict|
            entity.delete_attribute(dict, key) if entity.respond_to?(:delete_attribute)
          end
        end

        dictionaries = entity.attribute_dictionaries if entity.respond_to?(:attribute_dictionaries)
        rm_dict_names.each { |dict| dictionaries.delete(dict) if dictionaries && dictionaries.respond_to?(:delete) }
      rescue StandardError
        nil
      end

      def write_space_attributes(entity, group_name, catalog_item)
        space_type = (catalog_item['type'] || catalog_item[:type]).to_s.strip
        warn 'space_type : empty' if space_type.empty?

        entity.set_attribute(ULOL::RMHelper::RM_HELPER_DICT, ULOL::RMHelper::RM_HELPER_SPACE_TYPE_KEY, space_type)
        entity.set_attribute(ULOL::RMHelper::RM_HELPER_DICT, ULOL::RMHelper::RM_HELPER_GROUP_KEY, group_name.to_s)
        entity.set_attribute(ULOL::RMHelper::RM_HELPER_DICT, ULOL::RMHelper::RM_HELPER_ENTRY_KEY, catalog_item[:name].to_s)
      end

      def rm_dict_names
        [
          ULOL::RMHelper::RM_HELPER_DICT,
          ULOL::RMHelper::RM_HELPER_LEGACY_DICT
        ].uniq
      end

      def inspect_selected_solid_groups(selection)
        puts '--- RM outliner inspection start ---'
        count = 0
        seen = {}
        selection.each do |entity|
          count += inspect_solid_groups(entity, absolute_path(entity), seen)
        end
        puts "--- RM outliner inspection end: #{count} solid group(s) ---"
        count
      end

      def inspect_solid_groups(entity, path, seen, count = 0)
        return count unless entity_valid?(entity)

        if ULOL::RMHelper.solid_entity?(entity)
          key = entity_key(entity)
          unless seen[key]
            print_solid_group_info(entity, path)
            seen[key] = true
            count += 1
          end
        end

        child_entities_for(entity)&.each do |child|
          next unless sketchup_container?(child)

          count = inspect_solid_groups(child, path + [display_name(child)], seen, count)
        end
        count
      end

      def print_solid_group_info(entity, path)
        report = material_uniform_report(entity)
        puts "[RM solid]"
        puts "  path: #{path.join(' > ')}"
        puts "  class: #{entity.class}"
        puts "  name: #{display_name(entity)}"
        puts "  RM_Space: #{rm_space_attributes?(entity) ? 'YES' : 'NO'}"
        puts "  all_faces_same_material: #{report[:uniform] ? 'YES' : 'NO'}"
        puts "  material_signature: #{report[:signature].inspect}"
        puts "  front_materials: #{report[:front].inspect}"
        puts "  back_materials: #{report[:back].inspect}"
        puts "  face_count: #{report[:face_count]}"
      end

      def absolute_path(entity)
        model = Sketchup.active_model
        path = find_entity_path(model.entities, entity) if model
        path || [display_name(entity)]
      rescue StandardError
        [display_name(entity)]
      end

      def find_entity_path(entities, target, prefix = [])
        entities.each do |entity|
          next unless sketchup_container?(entity)

          path = prefix + [display_name(entity)]
          return path if same_entity?(entity, target)

          found = find_entity_path(child_entities_for(entity), target, path)
          return found if found
        end
        nil
      end

      def entity_key(entity)
        return entity.persistent_id if entity.respond_to?(:persistent_id)

        entity.object_id
      end

      def display_name(entity)
        name = entity.respond_to?(:name) ? entity.name.to_s.strip : ''
        return name unless name.empty?

        entity.class.to_s
      rescue StandardError
        '<deleted entity>'
      end

      def collect_sync_candidates(selection, group_name)
        groups = selection.flat_map { |entity| collect_group_entities(entity) }
        solid_groups = groups.select { |item| ULOL::RMHelper.solid_entity?(item[:entity]) }
        solid_groups = unique_entity_items(solid_groups)
        with_attrs = solid_groups.select { |item| rm_space_attributes?(item[:entity]) }
        without_attrs = solid_groups - with_attrs
        uniform_materials = without_attrs.select { |item| uniform_material_signature(item[:entity]) }

        attr_candidates = with_attrs.map do |item|
          item.merge(entry: entry_from_attributes(item[:entity], group_name))
        end
        material_candidates = uniform_materials.map do |item|
          item.merge(entry: entry_from_materials(item[:entity], group_name))
        end
        (attr_candidates + material_candidates).sort_by { |item| -item[:depth].to_i }
      end

      def unique_entity_items(items)
        seen = {}
        items.each_with_object([]) do |item, memo|
          key = entity_key(item[:entity])
          next if seen[key]

          seen[key] = true
          memo << item
        end
      end

      def collect_group_entities(entity, transform = nil, memo = [], depth = 0)
        return memo unless entity_valid?(entity)

        current_transform = transform ? transform_for(entity, transform) : world_transform_for(entity)
        memo << { entity: entity, transform: current_transform, depth: depth } if sketchup_container?(entity)
        child_entities_for(entity)&.each { |child| collect_group_entities(child, current_transform, memo, depth + 1) }
        memo
      end

      def transform_for(entity, parent_transform)
        return parent_transform * entity.transformation if entity.respond_to?(:transformation)

        parent_transform
      end

      def identity_transformation
        defined?(Geom::Transformation) ? Geom::Transformation.new : nil
      end

      def sketchup_container?(entity)
        (defined?(Sketchup::Group) && entity.is_a?(Sketchup::Group)) ||
          (defined?(Sketchup::ComponentInstance) && entity.is_a?(Sketchup::ComponentInstance))
      end

      def entity_valid?(entity)
        return false unless entity
        return entity.valid? if entity.respond_to?(:valid?)

        true
      rescue StandardError
        false
      end

      def rm_space_attributes?(entity)
        rm_dict_names.any? do |dict|
          !entity.get_attribute(dict, ULOL::RMHelper::RM_HELPER_SPACE_TYPE_KEY, nil).to_s.strip.empty? ||
            !entity.get_attribute(dict, ULOL::RMHelper::RM_HELPER_ENTRY_KEY, nil).to_s.strip.empty?
        end
      end

      def child_entities_for(entity)
        return nil unless entity_valid?(entity)

        return entity.entities if entity.respond_to?(:entities)
        return entity.definition.entities if entity.respond_to?(:definition) && entity.definition.respond_to?(:entities)

        nil
      end

      def synced_entry_for(entity, group_name)
        entry_from_attributes(entity, group_name) || entry_from_materials(entity, group_name)
      end

      def entry_from_attributes(entity, group_name)
        return nil unless entity.respond_to?(:get_attribute)

        stored_group = rm_attribute(entity, ULOL::RMHelper::RM_HELPER_GROUP_KEY).to_s
        return nil unless stored_group.empty? || stored_group == group_name.to_s

        entry_name = rm_attribute(entity, ULOL::RMHelper::RM_HELPER_ENTRY_KEY).to_s.strip
        entry_name = parsed_entry_name(entity.name, group_name).to_s.strip if entry_name.empty?
        entry_name = parsed_space_group_name(entity.name).to_s.strip if entry_name.empty?
        return entry_from_space_type(entity, group_name) if entry_name.empty?
        return nil if entry_name.empty?

        @catalog.find(group_name, entry_name)
      rescue StandardError
        nil
      end

      def entry_from_space_type(entity, group_name)
        space_type = rm_attribute(entity, ULOL::RMHelper::RM_HELPER_SPACE_TYPE_KEY).to_s.strip
        return nil if space_type.empty?

        matches = @catalog.entries_for(group_name).select { |entry| entry[:type].to_s == space_type }
        matches.length == 1 ? matches.first : nil
      end

      def rm_attribute(entity, key)
        rm_dict_names.each do |dict|
          value = entity.get_attribute(dict, key, nil)
          return value unless value.to_s.strip.empty?
        end
        nil
      end

      def parsed_entry_name(name, group_name)
        prefix = "#{group_name}_"
        suffix = '_RM'
        text = name.to_s
        return nil unless text.start_with?(prefix) && text.end_with?(suffix)

        text[prefix.length...(text.length - suffix.length)]
      end

      def parsed_space_group_name(name)
        suffix = ' RM'
        text = name.to_s.strip
        return nil unless text.end_with?(suffix)

        text[0...(text.length - suffix.length)]
      end

      def entry_from_materials(entity, group_name)
        signature = uniform_material_signature(entity)
        return nil unless signature

        @catalog.entries_for(group_name).find { |entry| entry_signature(entry) == signature }
      end

      def uniform_material_signature(entity)
        report = material_uniform_report(entity)
        report[:uniform] ? report[:signature] : nil
      end

      def material_uniform_report(entity)
        face_materials = face_materials_for(entity)
        front = face_materials.map { |item| material_signature(item[:front]) }.uniq
        back = face_materials.map { |item| material_signature(item[:back]) }.uniq
        uniform = !face_materials.empty? && front.length == 1 && back.length == 1
        signature = uniform ? { frontface: front.first, backface: back.first } : nil

        {
          uniform: uniform,
          signature: signature,
          front: front,
          back: back,
          face_count: face_materials.length
        }
      end

      def entry_signature(entry)
        {
          frontface: catalog_face_signature(entry[:faces][:frontface]),
          backface: catalog_face_signature(entry[:faces][:backface])
        }
      end

      def catalog_face_signature(face)
        return nil if face.nil? || default_material?(face)

        { rgba: [face[:red].to_i, face[:green].to_i, face[:blue].to_i, 1.0] }
      end

      def material_signature(material)
        return nil unless material

        color = material.color
        alpha = material.respond_to?(:alpha) ? material.alpha.to_f : 1.0
        { rgba: [color.red, color.green, color.blue, alpha.round(3)] }
      end

      def face_materials_for(entity, inherited_front = nil, memo = [])
        return memo unless entity_valid?(entity)

        next_inherited = entity.respond_to?(:material) && entity.material ? entity.material : inherited_front
        if entity.is_a?(Sketchup::Face)
          memo << {
            front: entity.material || next_inherited,
            back: entity.back_material
          }
          return memo
        end

        child_entities_for(entity)&.each { |child| face_materials_for(child, next_inherited, memo) }
        memo
      end

      def faces_for(entity, memo = [])
        return memo unless entity_valid?(entity)

        memo << entity if entity.is_a?(Sketchup::Face)
        child_entities_for(entity)&.each { |child| faces_for(child, memo) }
        memo
      end

      def organize_entity(entity, entry_name, floor, transform = nil)
        model = Sketchup.active_model
        return unless model

        root_group = find_or_create_group(model.entities, 'RM', exclude: [entity])
        floor_group = find_or_create_group(root_group.entities, floor_name(floor), exclude: [entity])
        space_group = find_or_create_group(floor_group.entities, "#{entry_name} RM", exclude: [entity])
        original_name = entity.name.to_s if entity.respond_to?(:name)
        moved = move_group_instance(entity, space_group, transform)
        moved.name = original_name if moved && moved.respond_to?(:name=)
        moved
      rescue StandardError => e
        warn "RM organize failed: #{e.message}"
        nil
      end

      def find_or_create_group(entities, name, exclude: [])
        excluded = exclude.compact
        group = entities.grep(Sketchup::Group).find do |item|
          item.name == name && excluded.none? { |entity| same_entity?(item, entity) }
        end
        return group if group

        group = entities.add_group
        group.name = name
        group
      end

      def same_entity?(left, right)
        return false unless entity_valid?(left) && entity_valid?(right)

        left == right
      rescue StandardError
        false
      end

      def move_group_instance(entity, target_group, transform)
        return nil unless entity_valid?(entity)
        target_entities = target_group.entities
        return entity if parent_entities(entity) == target_entities
        return nil unless entity.respond_to?(:definition)

        source_world = transform || entity.transformation
        target_local = target_local_transform(target_group, source_world)
        moved = target_entities.add_instance(entity.definition, target_local)
        copy_rm_attributes(entity, moved)
        entity.erase! if entity.respond_to?(:erase!) && entity_valid?(entity)
        moved
      end

      def target_local_transform(target_group, source_world)
        target_world = world_transform_for(target_group)
        target_world.inverse * source_world
      rescue StandardError => e
        warn "RM transform conversion failed: #{e.message}"
        source_world
      end

      def world_transform_for(target)
        model = Sketchup.active_model
        path = transformation_path_to(model.entities, target) if model
        return identity_transformation unless path

        path.reduce(identity_transformation) { |memo, entity| transform_for(entity, memo) }
      end

      def transformation_path_to(search_entities, target, path = [])
        search_entities.each do |entity|
          next unless sketchup_container?(entity)

          next_path = path + [entity]
          return next_path if same_entity?(entity, target)

          found = transformation_path_to(child_entities_for(entity), target, next_path)
          return found if found
        end
        nil
      end

      def copy_rm_attributes(source, target)
        return unless entity_valid?(source) && entity_valid?(target)

        rm_dict_names.each do |dict|
          [
            ULOL::RMHelper::RM_HELPER_SPACE_TYPE_KEY,
            ULOL::RMHelper::RM_HELPER_GROUP_KEY,
            ULOL::RMHelper::RM_HELPER_ENTRY_KEY
          ].each do |key|
            value = source.get_attribute(dict, key, nil)
            target.set_attribute(ULOL::RMHelper::RM_HELPER_DICT, key, value) unless value.to_s.strip.empty?
          end
        end
      rescue StandardError
        nil
      end

      def parent_entities(entity)
        return nil unless entity_valid?(entity)

        parent = entity.parent if entity.respond_to?(:parent)
        return parent.entities if parent.respond_to?(:entities)
        return parent if defined?(Sketchup::Entities) && parent.is_a?(Sketchup::Entities)

        nil
      end
    end
  end
end
