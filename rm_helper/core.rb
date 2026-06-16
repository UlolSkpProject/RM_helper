# encoding: UTF-8

require 'sketchup.rb'
require 'json'

module ULOL
  module RMHelper
    ROOT_PATH = File.expand_path('..', __dir__) unless const_defined?(:ROOT_PATH)

    require_relative 'material_catalog'
    require_relative 'material_service'
    require_relative 'tag_palette_service'
    require_relative 'ui/color_dialog'
    require_relative 'ui/tag_palette_dialog'

    class << self
      def catalog
        @catalog ||= MaterialCatalog.load(File.join(__dir__, 'data'))
      end

      def material_service
        @material_service ||= MaterialService.new(catalog)
      end

      def tag_palette_service
        @tag_palette_service ||= TagPaletteService.new(catalog, material_service)
      end

      def reload!
        @catalog = MaterialCatalog.load(File.join(__dir__, 'data'))
        @material_service = MaterialService.new(@catalog)
        @tag_palette_service = TagPaletteService.new(@catalog, @material_service)
        @dialog = nil unless @dialog && @dialog.visible?
        @tag_palette_dialog = nil unless @tag_palette_dialog && @tag_palette_dialog.visible?
      end

      def show_dialog
        reload!
        @dialog = nil unless @dialog && @dialog.visible?
        @dialog ||= UI::ColorDialog.new(catalog, material_service)
        @dialog.show
      end

      def show_tag_palette_dialog
        reload!
        @tag_palette_dialog = nil unless @tag_palette_dialog && @tag_palette_dialog.visible?
        @tag_palette_dialog ||= UI::TagPaletteDialog.new(tag_palette_service)
        @tag_palette_dialog.show
      end

      def apply_palette_by_tag
        show_tag_palette_dialog
      end

      def close_dialogs
        @dialog.close if @dialog && @dialog.respond_to?(:close)
        @tag_palette_dialog.close if @tag_palette_dialog && @tag_palette_dialog.respond_to?(:close)
        @dialog = nil
        @tag_palette_dialog = nil
      end

      def register_menu
        return if @menu_registered

        extension_menu = ::UI.menu('Extensions').add_submenu('RM Color Helper')
        extension_menu.add_item('Open Palette') { show_dialog }
        extension_menu.add_item('Apply Palette Based on Tag') { apply_palette_by_tag }
        ::UI.add_context_menu_handler do |menu|
          next unless selected_paintable? || selected_tag_palette_root?

          submenu = menu.add_submenu('RM Color Helper')
          submenu.add_item('Open Palette') { show_dialog } if selected_paintable?
          submenu.add_item('Apply Palette Based on Tag') { apply_palette_by_tag } if selected_tag_palette_root?
        end
        @menu_registered = true
      end

      def selected_paintable?
        model = Sketchup.active_model
        return false unless model

        model.selection.any? { |entity| paintable_selection_entity?(entity) }
      end

      def selected_solid_entities
        model = Sketchup.active_model
        return [] unless model

        model.selection.select { |entity| solid_entity?(entity) }
      end

      def selected_tag_palette_root?
        model = Sketchup.active_model
        return false unless model

        model.selection.any? { |entity| tag_palette_root?(entity) }
      end

      def solid_entity?(entity)
        entity.respond_to?(:manifold?) && entity.manifold?
      rescue StandardError
        false
      end

      def paintable_selection_entity?(entity)
        return true if solid_entity?(entity)

        child_entities = child_entities_for(entity)
        child_entities&.any? { |child| solid_entity?(child) }
      end

      def child_entities_for(entity)
        return nil unless entity.respond_to?(:valid?) && entity.valid?
        return entity.entities if entity.respond_to?(:entities)
        return entity.definition.entities if entity.respond_to?(:definition)

        nil
      end

      def tag_palette_root?(entity)
        floor_groups = child_entities_for(entity)&.select { |child| rm_group_name?(child) }
        return false unless floor_groups && floor_groups.any?

        floor_groups.any? do |floor_group|
          child_entities_for(floor_group)&.any? { |child| rm_group_name?(child) }
        end
      end

      def rm_group_name?(entity)
        entity.respond_to?(:name) && entity.name.to_s.end_with?(' RM')
      end
    end
  end
end

ULOL::RMHelper.register_menu
