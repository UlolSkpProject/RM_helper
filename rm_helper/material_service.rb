# encoding: UTF-8

module ULOL
  module RMHelper
    class MaterialService
      def initialize(catalog)
        @catalog = catalog
      end

      def apply(group_name, entry_name)
        selection = Sketchup.active_model.selection.to_a
        return root_selection_error if selection.any? { |entity| rm_root?(entity) }

        result = apply_to_entities(group_name, entry_name, selection)
        return result unless result[:ok]

        { ok: true, message: "#{result[:entry_name]} 적용 완료: #{result[:face_count]}개 Face" }
      end

      def apply_to_entities(group_name, entry_name, entities, operation_name: 'Apply RM Color')
        entry = @catalog.find(group_name, entry_name)
        materials = materials_for(entry)
        model = Sketchup.active_model
        selection = paint_targets_for(entities)
        return { ok: false, message: '선택된 Face 또는 Group이 없습니다.', face_count: 0 } if selection.empty?

        model.start_operation(operation_name, true) if operation_name
        count = selection.sum { |e| paint_entity(e, materials) }
        model.commit_operation if operation_name
        { ok: true, entry_name: entry[:name], face_count: count }
      rescue StandardError => e
        Sketchup.active_model&.abort_operation rescue nil if operation_name
        { ok: false, message: e.message, face_count: 0 }
      end

      def clear_selection
        model = Sketchup.active_model
        selected = model.selection.to_a
        return root_selection_error if selected.any? { |entity| rm_root?(entity) }

        selection = paint_targets_for(selected)
        return { ok: false, message: '선택된 Face 또는 Group이 없습니다.' } if selection.empty?

        model.start_operation('Clear RM Color', true)
        cleared = selection.sum { |entity| clear_entity(entity) }
        model.commit_operation

        { ok: true, message: "재질 제거 완료: #{cleared}개 Face" }
      rescue StandardError => e
        Sketchup.active_model&.abort_operation rescue nil
        { ok: false, message: e.message }
      end

      private

      def paint_targets_for(selection)
        selection.select { |entity| paint_target?(entity) }.uniq
      end

      def rm_root?(entity)
        ULOL::RMHelper.respond_to?(:tag_palette_root?) && ULOL::RMHelper.tag_palette_root?(entity)
      end

      def root_selection_error
        { ok: false, message: 'RM 루트는 직접 적용/제거 대상이 아닙니다. 내부 그룹을 선택하세요.' }
      end

      def materials_for(entry)
        front_face = entry.dig(:faces, :frontface)
        front_material = material_for(entry, :frontface, front_face)
        back_face = entry.dig(:faces, :backface)
        back_material = back_face ? material_for(entry, :backface, back_face) : front_material

        { frontface: front_material, backface: back_material }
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

      def sketchup_material_name(_entry, _face_key, face)
        face[:material_name].to_s.strip
      end

      def default_material?(face)
        name = face[:material_name].to_s.strip
        name.empty? || name == '기본재질'
      end

      def paint_entity(entity, materials)
        if entity.is_a?(Sketchup::Face)
          paint_face(entity, materials)
          return 1
        end

        entity.material = nil if container_entity?(entity)

        count = 0
        child_entities = child_entities_for(entity)
        child_entities&.each { |child| count += paint_entity(child, materials) }
        count
      end

      def paint_face(face, materials)
        face.material = materials.fetch(:frontface)
        face.back_material = materials.fetch(:backface)
      end

      def clear_entity(entity)
        if entity.is_a?(Sketchup::Face)
          entity.material = nil
          entity.back_material = nil
          return 1
        end

        entity.material = nil if container_entity?(entity)

        count = 0
        child_entities_for(entity)&.each { |child| count += clear_entity(child) }
        count
      end

      def container_entity?(entity)
        entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)
      end

      def paint_target?(entity)
        return false unless entity.respond_to?(:valid?) && entity.valid?

        entity.is_a?(Sketchup::Face) || container_entity?(entity)
      rescue StandardError
        false
      end

      def child_entities_for(entity)
        return nil unless entity.respond_to?(:valid?) && entity.valid?
        return entity.entities if entity.respond_to?(:entities)
        return entity.definition.entities if entity.respond_to?(:definition)

        nil
      end
    end
  end
end
