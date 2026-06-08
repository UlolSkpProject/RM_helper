# encoding: UTF-8

require 'sketchup.rb'
require 'json'

module ULOL
  module RMHelper
    ROOT_PATH = File.expand_path('..', __dir__) unless const_defined?(:ROOT_PATH)

    require_relative 'material_catalog'
    require_relative 'material_service'
    require_relative 'ui/color_dialog'

    class << self
      def catalog
        @catalog ||= MaterialCatalog.load(File.join(__dir__, 'data'))
      end

      def material_service
        @material_service ||= MaterialService.new(catalog)
      end

      def reload!
        @catalog = MaterialCatalog.load(File.join(__dir__, 'data'))
        @material_service = MaterialService.new(@catalog)
        @dialog = nil unless @dialog && @dialog.visible?
      end

      def show_dialog
        reload!
        @dialog = nil unless @dialog && @dialog.visible?
        @dialog ||= UI::ColorDialog.new(catalog, material_service)
        @dialog.show
      end

      def close_dialogs
        @dialog.close if @dialog && @dialog.respond_to?(:close)
        @dialog = nil
      end

      def register_menu
        return if @menu_registered

        ::UI.menu('Extensions').add_item('RM Color Helper') { show_dialog }
        ::UI.add_context_menu_handler do |menu|
          next unless selected_paintable?

          submenu = menu.add_submenu('RM Color Helper')
          submenu.add_item('Open Palette') { show_dialog }
        end
        @menu_registered = true
      end

      def selected_paintable?
        selected_solid_entities.any?
      end

      def selected_solid_entities
        model = Sketchup.active_model
        return [] unless model

        model.selection.select { |entity| solid_entity?(entity) }
      end

      def solid_entity?(entity)
        entity.respond_to?(:manifold?) && entity.manifold?
      rescue StandardError
        false
      end
    end
  end
end

ULOL::RMHelper.register_menu
