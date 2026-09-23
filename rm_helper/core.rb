# encoding: UTF-8

require 'sketchup.rb'
require 'json'
require_relative 'seoul_space_toolbar'

module SeoulSpacePluginsMenu
  desired_groups = %i[tag rm verify indoorgml obj manager].freeze
  if const_defined?(:EXPECTED_GROUPS, false) && const_get(:EXPECTED_GROUPS) != desired_groups
    remove_const(:EXPECTED_GROUPS)
  end
  const_set(:EXPECTED_GROUPS, desired_groups) unless const_defined?(:EXPECTED_GROUPS, false)
  const_set(:FALLBACK_DELAY, 0.25) unless const_defined?(:FALLBACK_DELAY, false)

  @groups ||= {}
  @timer_id = nil unless instance_variable_defined?(:@timer_id)
  @built = false unless instance_variable_defined?(:@built)
  @built_groups ||= if @built
                      @groups.keys.each_with_object({}) { |key, memo| memo[key] = true }
                    else
                      {}
                    end
  @group_registered = false unless instance_variable_defined?(:@group_registered)

  class << self
    def korean?
      return false unless defined?(::Sketchup) && ::Sketchup.respond_to?(:get_locale)

      ::Sketchup.get_locale.to_s.downcase.start_with?('ko')
    end

    def text(english, korean)
      korean? ? korean : english
    end

    # Compatibility for older extensions that still add a group directly.
    def add_group
      target_menu = menu
      target_menu.add_separator if @group_registered
      result = yield(target_menu)
      @group_registered = true
      result
    end

    def register(group, order:, &builder)
      raise ArgumentError, 'menu builder is required' unless builder

      key = group.to_sym
      @groups[key] = {
        order: Integer(order),
        builder: builder
      }

      if @built
        append_group(key)
      elsif ready?
        cancel_timer
        build
      else
        schedule_build
      end
    end

    private

    def menu
      @menu ||= ::UI.menu('Extensions').add_submenu(
        text('SeoulSpace Plugins', 'SeoulSpace 플러그인')
      )
    end

    def ready?
      (EXPECTED_GROUPS - @groups.keys).empty?
    end

    def schedule_build
      return if @built
      return unless ::UI.respond_to?(:start_timer)

      cancel_timer
      @timer_id = ::UI.start_timer(FALLBACK_DELAY, false) do
        @timer_id = nil
        build
      end
    end

    def cancel_timer
      return unless @timer_id

      ::UI.stop_timer(@timer_id)
      @timer_id = nil
    rescue StandardError
      @timer_id = nil
    end

    def build
      return if @built || @groups.empty?

      target_menu = menu
      @built_groups = {}

      @groups.sort_by { |_key, group| group[:order] }.each_with_index do |(key, group), index|
        target_menu.add_separator if index.positive?
        group[:builder].call(target_menu)
        @built_groups[key] = true
      end

      @built = true
    rescue StandardError => e
      puts "[SeoulSpacePluginsMenu] Build failed: #{e.class}: #{e.message}"
    end

    def append_group(key)
      return if @built_groups[key]

      group = @groups[key]
      return unless group

      target_menu = menu
      target_menu.add_separator unless @built_groups.empty?
      group[:builder].call(target_menu)
      @built_groups[key] = true
    rescue StandardError => e
      puts "[SeoulSpacePluginsMenu] Late group append failed (#{key}): #{e.class}: #{e.message}"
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
          SeoulSpacePluginsMenu.text(
            'Apply RM materials by Tag or custom rules.',
            'Tag 또는 사용자 정의 기준에 따라 RM 재질을 적용합니다.'
          ),
          icon: 'open_palette_32.svg'
        ) { show_tag_palette_dialog }
        apply_by_tag_command.tooltip = SeoulSpacePluginsMenu.text(
          'RM Material Apply',
          'RM 재질 적용'
        )

        SeoulSpacePluginsMenu.register(:rm, order: 20) do |menu|
          menu.add_item(apply_by_tag_command)
        end
        ::UI.add_context_menu_handler do |menu|
          next unless selected_tag_palette_root?

          submenu = menu.add_submenu('SeoulSpace RM Helper')
          submenu.add_item(apply_by_tag_command)
        end

        SeoulSpaceToolbar.register(:rm, order: 20, items: [apply_by_tag_command])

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
