# encoding: UTF-8

module ULOL
  module RMHelper
    class MaterialService
      def initialize(catalog)
        @catalog = catalog
      end

      def create_all(group_name)
        count = 0
        @catalog.entries_for(group_name).each do |entry|
          entry[:faces].each do |face_key, face|
            next if default_material?(face)

            material_for(entry, face_key, face)
            count += 1
          end
        end
        { ok: true, message: "#{group_name} 재질 #{count}개 생성 완료" }
      rescue StandardError => e
        { ok: false, message: e.message }
      end

      def apply(group_name, entry_name)
        entry = @catalog.find(group_name, entry_name)
        materials = entry[:faces].each_with_object({}) do |(face_key, face), memo|
          memo[face_key] = material_for(entry, face_key, face)
        end

        model = Sketchup.active_model
        selection = model.selection.to_a
        return { ok: false, message: '선택된 객체가 없습니다.' } if selection.empty?

        model.start_operation('Apply RM Color', true)
        painted = selection.sum { |entity| paint_entity(entity, materials) }
        model.commit_operation

        { ok: true, message: "#{entry[:name]} 적용 완료: #{painted}개 Face" }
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

      def sketchup_material_name(entry, face_key, face)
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

        count = 0
        if entity.respond_to?(:entities)
          entity.entities.each { |child| count += paint_entity(child, materials) }
        elsif entity.respond_to?(:definition) && entity.definition.respond_to?(:entities)
          entity.definition.entities.each { |child| count += paint_entity(child, materials) }
        elsif entity.respond_to?(:material=)
          entity.material = materials[:frontface] if materials.key?(:frontface)
        end
        count
      end

      def paint_face(face, materials)
        face.material = materials[:frontface] if materials.key?(:frontface)
        face.back_material = materials[:backface] if materials.key?(:backface)
      end
    end
  end
end
