# encoding: UTF-8

require 'sketchup.rb'

module ULOL
  module RMHelper
    module ClearSelectedContainerMaterials
      module_function

      def run
        model = Sketchup.active_model
        roots = model.selection.select { |entity| container?(entity) }

        if roots.empty?
          ::UI.messagebox('그룹 또는 컴포넌트를 선택해 주세요.')
          return
        end

        operation_started = false
        model.start_operation('Clear Group and Component Materials', true)
        operation_started = true

        visited = {}
        cleared = roots.sum { |root| clear_container_tree(root, visited) }

        model.commit_operation
        operation_started = false
        model.active_view.invalidate
        ::UI.messagebox("#{cleared}개 그룹/컴포넌트의 재질을 제거했습니다.\nFace 재질은 변경하지 않았습니다.")
      rescue StandardError => e
        model&.abort_operation if operation_started
        ::UI.messagebox("재질 제거 중 오류가 발생했습니다.\n#{e.message}")
      end

      def clear_container_tree(entity, visited)
        return 0 unless container?(entity) && entity.valid?

        key = entity.object_id
        return 0 if visited[key]

        visited[key] = true
        entity.material = nil

        1 + child_entities_for(entity).sum do |child|
          clear_container_tree(child, visited)
        end
      end

      def child_entities_for(entity)
        return entity.entities if entity.is_a?(Sketchup::Group)

        entity.definition.entities
      end

      def container?(entity)
        entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)
      end
    end
  end
end

ULOL::RMHelper::ClearSelectedContainerMaterials.run
