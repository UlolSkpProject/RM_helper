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

      def open_color_palette
        show_dialog
      end

      def apply_material_depends_on_tag
        apply_palette_by_tag
      end

      def close_dialogs
        @dialog.close if @dialog && @dialog.respond_to?(:close)
        @tag_palette_dialog.close if @tag_palette_dialog && @tag_palette_dialog.respond_to?(:close)
        @dialog = nil
        @tag_palette_dialog = nil
      end

      def register_menu
        return if @menu_registered

        open_color_palette_command = create_command(
          SeoulSpacePluginsMenu.text('Open Color Palette', '팔레트 열기'),
          'Open RM color palette',
          icon: 'open_palette_32.svg'
        ) { open_color_palette }
        apply_material_depends_on_tag_command = create_command(
          SeoulSpacePluginsMenu.text('Apply Material Depends on Tag', '태그 기반 일괄 처리'),
          'Apply RM material palette based on selected tag hierarchy',
          icon: 'apply_palette_based_on_tag_32.svg'
        ) { apply_material_depends_on_tag }

        extension_menu = SeoulSpacePluginsMenu.add_group do |menu|
          menu.add_submenu(SeoulSpacePluginsMenu.text('RM Helper', 'RM 도우미'))
        end
        extension_menu.add_item(open_color_palette_command)
        extension_menu.add_item(apply_material_depends_on_tag_command)
        ::UI.add_context_menu_handler do |menu|
          next unless selected_paintable? || selected_tag_palette_root?

          submenu = menu.add_submenu('RM Color Helper')
          submenu.add_item(open_color_palette_command) if selected_paintable?
          submenu.add_item(apply_material_depends_on_tag_command) if selected_tag_palette_root?
        end

        toolbar = ::UI::Toolbar.new('RM Color Helper')
        toolbar.add_item(open_color_palette_command)
        toolbar.add_item(apply_material_depends_on_tag_command)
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

      def selected_paintable?
        model = Sketchup.active_model
        return false unless model

        model.selection.any? { |entity| paintable_selection_entity?(entity) }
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
