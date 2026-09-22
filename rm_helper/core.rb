# encoding: UTF-8

require 'sketchup.rb'
require 'json'

unless defined?(SeoulSpacePluginsMenu)
  module SeoulSpacePluginsMenu
    def self.korean?
      return false unless defined?(::Sketchup) && ::Sketchup.respond_to?(:get_locale)

      ::Sketchup.get_locale.to_s.downcase.start_with?('ko')
    end

    def self.text(english, korean)
      korean? ? korean : english
    end

    def self.menu
      @menu ||= ::UI.menu('Extensions').add_submenu(
        text('SeoulSpace Plugins', '서울시 공간구축사업 Plugins')
      )
    end

    def self.add_group
      target_menu = menu
      target_menu.add_separator if @group_registered
      result = yield(target_menu)
      @group_registered = true
      result
    end
  end
end

module ULOL
  module RMHelper
    ROOT_PATH = File.expand_path('..', __dir__) unless const_defined?(:ROOT_PATH)

    require_relative 'material_catalog'
    require_relative 'material_service'
    require_relative 'tag_palette_service'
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
        @tag_palette_dialog = nil unless @tag_palette_dialog && @tag_palette_dialog.visible?
      end

      def show_tag_palette_dialog
        if @tag_palette_dialog && @tag_palette_dialog.visible?
          @tag_palette_dialog.show
          return
        end

        reload!
        @tag_palette_dialog = UI::TagPaletteDialog.new(tag_palette_service, material_service)
        @tag_palette_dialog.show
      end

      def close_dialogs
        @tag_palette_dialog.close if @tag_palette_dialog && @tag_palette_dialog.respond_to?(:close)
        @tag_palette_dialog = nil
      end

      def register_menu
        return if @menu_registered

        apply_by_tag_command = create_command(
          SeoulSpacePluginsMenu.text('Apply Material by Tag', 'Tag 기반 재질 적용'),
          'Open Tag-based material assignment dialog',
          icon: 'open_palette_32.svg'
        ) { show_tag_palette_dialog }

        SeoulSpacePluginsMenu.add_group do |menu|
          menu.add_item(apply_by_tag_command)
        end
        ::UI.add_context_menu_handler do |menu|
          next unless selected_tag_palette_root?

          submenu = menu.add_submenu('SeoulSpace RM Helper')
          submenu.add_item(apply_by_tag_command)
        end

        toolbar = ::UI::Toolbar.new('SeoulSpace RM Helper')
        toolbar.add_item(apply_by_tag_command)
        toolbar.show

        @menu_registered = true
      end

      def create_command(label, tooltip, icon: nil, &block)
        command = ::UI::Command.new(label) { block.call }
        command.tooltip = tooltip
        command.status_bar_text = tooltip
        assign_command_icon(command, icon) if icon
        command
      end

      def assign_command_icon(command, icon)
        path = icon_path(icon)
        return unless File.exist?(path)

        command.small_icon = path
        command.large_icon = path
      rescue StandardError => e
        puts "[RMHelper] Command icon failed: #{e.class}: #{e.message}"
      end

      def icon_path(filename)
        File.join(__dir__, 'icons', filename)
      end

      def selected_tag_palette_root?
        model = Sketchup.active_model
        return false unless model

        model.selection.any? { |entity| tag_palette_root?(entity) }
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
