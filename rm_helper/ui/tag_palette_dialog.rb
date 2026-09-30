# encoding: UTF-8

require_relative '../model_building_type'

module ULOL
  module RMHelper
    module UI
      class TagPaletteDialog
        WIDTH = 860
        HEIGHT = 680
        HTML_PATH = File.join(__dir__, 'tag_palette_dialog.html').freeze

        def initialize(service, material_service)
          @service = service
          @material_service = material_service
          @pinned_roots = []
          @pinned_model = nil
        end

        def show
          clear_pin_if_model_changed
          if @dialog && @dialog.visible?
            @dialog.bring_to_front
            push_payload
            return
          end

          dialog.show
        end

        def visible?
          @dialog && @dialog.visible?
        rescue StandardError
          false
        end

        def close
          @dialog.close if visible?
          @dialog = nil
        end

        private

        def dialog
          @dialog ||= begin
            dlg = ::UI::HtmlDialog.new(
              dialog_title: 'SeoulSpace RM Helper',
              preferences_key: 'ULOL.RMHelper.TagPaletteDialog.compact',
              width: WIDTH,
              height: HEIGHT,
              min_width: 840,
              min_height: 460,
              resizable: true,
              style: ::UI::HtmlDialog::STYLE_DIALOG
            )
            dlg.set_file(HTML_PATH)
            register_callbacks(dlg)
            dlg.set_on_closed { @dialog = nil }
            dlg
          end
        end

        def register_callbacks(dlg)
          dlg.add_action_callback('ready') { push_payload }
          dlg.add_action_callback('refresh') { push_payload }
          dlg.add_action_callback('rootOptions') { call_dialog('receiveRootOptions', root_options) }
          dlg.add_action_callback('chooseRoot') do |_context, root_id|
            if choose_root(root_id)
              push_payload
              call_dialog('receiveRootSelection', { ok: true })
            else
              call_dialog('receiveRootSelection', { ok: false, message: '최상위 그룹을 선택하세요.' })
            end
          end
          dlg.add_action_callback('selectionInfo') { push_selection_info }
          dlg.add_action_callback('applyColor') do |_context, json|
            request = JSON.parse(json)
            call_dialog('receiveDirectResult', @material_service.apply(request['group'], request['entry']))
            push_selection_info
          end
          dlg.add_action_callback('clearColor') do
            call_dialog('receiveDirectResult', @material_service.clear_selection)
            push_selection_info
          end
          dlg.add_action_callback('applyPalette') do |_context, json|
            request = JSON.parse(json)
            result = if valid_pinned_roots.empty?
                       { ok: false, message: 'RM 그룹을 선택하세요.' }
                     else
                       @service.roots = valid_pinned_roots
                       rows = @service.payload[:rows] || []
                       allowed = rows.select { |row| row[:rm_candidate] }.to_h { |row| [row[:id].to_s, row] }
                       assignments = Array(request['assignments']).filter_map do |assignment|
                         row = allowed[assignment['row_id'].to_s]
                         next unless row

                         {
                           'entity_ids' => row[:entity_ids],
                           'entry_name' => assignment['entry_name'],
                           'mapping_key' => row[:mapping_key]
                         }
                       end
                       @service.apply_assignments(request.merge('assignments' => assignments)) do |completed, total|
                         call_dialog('receiveProgress', { completed: completed, total: total })
                       rescue StandardError
                         nil
                       end
                     end
            call_dialog('receiveResult', result)
          end
          dlg.add_action_callback('resetMatching') do |_context, json|
            result = @service.reset_mappings(JSON.parse(json))
            result[:payload] = @service.payload if result[:ok]
            call_dialog('receiveResetResult', result)
          end
        end

        def push_payload
          @service.roots = valid_pinned_roots
          call_dialog(
            'receivePayload',
            @service.payload.merge(
              pinned_label: pinned_label,
              default_group: default_palette_group
            )
          )
          push_selection_info
        end

        def default_palette_group
          case ModelBuildingType.from_model(Sketchup.active_model)
          when 'subway' then '지하철'
          when 'public' then '공공기관'
          end
        end

        def root_options
          model = Sketchup.active_model
          return [] unless model

          model.entities.to_a.filter_map do |entity|
            next unless entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)

            {
              id: entity.persistent_id.to_s,
              name: entity.name.to_s.strip.empty? ? '(이름 없음)' : entity.name.to_s,
              selected: valid_pinned_roots.include?(entity)
            }
          end
        end

        def choose_root(root_id)
          model = Sketchup.active_model
          return false unless model

          entity = model.find_entity_by_persistent_id(root_id.to_i)
          return false unless entity && model.entities.to_a.include?(entity)
          return false unless entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)
          @pinned_model = model
          @pinned_roots = [entity]
          @service.roots = @pinned_roots
          true
        rescue StandardError
          false
        end

        def clear_pin_if_model_changed
          return if @pinned_model.nil? || @pinned_model.equal?(Sketchup.active_model)

          @pinned_roots = []
          @pinned_model = nil
        end

        def valid_pinned_roots
          clear_pin_if_model_changed
          model = Sketchup.active_model
          return [] unless model

          top_level = model.entities.to_a
          @pinned_roots.select { |entity| entity.respond_to?(:valid?) && entity.valid? && top_level.include?(entity) }
        end

        def pinned_label
          roots = valid_pinned_roots
          return 'RM 그룹 미지정' if roots.empty?

          first = roots.first.name.to_s.strip
          first = 'RM 그룹' if first.empty?
          first
        end

        def push_selection_info
          model = Sketchup.active_model
          selected = model ? model.selection.to_a : []
          roots_selected = selected.any? { |entity| ULOL::RMHelper.tag_palette_root?(entity) }
          targets = selected.select { |entity| entity.respond_to?(:valid?) && entity.valid? &&
            (entity.is_a?(Sketchup::Face) || entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance)) }
          first = targets.first
          name = selection_entity_name(first) if first
          label = if targets.empty?
                    '선택된 요소 없음'
                  elsif targets.length == 1
                    name
                  elsif targets.all? { |entity| entity.is_a?(Sketchup::Group) || entity.is_a?(Sketchup::ComponentInstance) }
                    "#{targets.length}개 그룹 선택됨"
                  else
                    "#{targets.length}개 요소 선택됨"
                  end
          paths = roots_selected ? [] : targets.map { |entity| selection_path(entity, model) }
          call_dialog('receiveSelectionInfo', { label: roots_selected ? '' : label, count: targets.length,
            enabled: !roots_selected && !targets.empty?, root_selected: roots_selected, paths: paths })
        end

        def selection_path(entity, model)
          parts = [entity]
          current = entity
          active_path = model.respond_to?(:active_path) ? Array(model.active_path) : []
          seen = { entity.object_id => true }

          64.times do
            parent = current.respond_to?(:parent) ? current.parent : nil
            break if parent.nil? || parent.equal?(model)

            instance = if parent.is_a?(Sketchup::Group) || parent.is_a?(Sketchup::ComponentInstance)
                         parent
                       elsif parent.respond_to?(:instances)
                         instances = parent.instances.select { |candidate| candidate.respond_to?(:valid?) && candidate.valid? }
                         active_path.reverse.find { |candidate| instances.include?(candidate) } ||
                           (instances.length == 1 ? instances.first : nil)
                       end
            break unless instance && !seen[instance.object_id]

            parts.unshift(instance)
            seen[instance.object_id] = true
            current = instance
          end

          parts = active_path + parts if parts.length == 1 && !active_path.empty? && !active_path.include?(entity)
          parts.map { |part| selection_entity_name(part) }.join('/')
        rescue StandardError
          selection_entity_name(entity)
        end

        def selection_entity_name(entity)
          name = entity.respond_to?(:name) ? entity.name.to_s.strip : ''
          name = entity.definition.name.to_s.strip if name.empty? && entity.respond_to?(:definition) && entity.definition.respond_to?(:name)
          return name unless name.empty?

          entity.is_a?(Sketchup::Face) ? 'Face' : '그룹'
        end

        def call_dialog(fn, payload)
          @dialog.execute_script("#{fn}(#{JSON.generate(payload)})") if @dialog
        end
      end
    end
  end
end
