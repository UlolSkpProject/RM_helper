# encoding: UTF-8

module ULOL
  module RMHelper
    module UI
      class TagPaletteDialog
        WIDTH = 920
        HEIGHT = 680
        HTML_PATH = File.join(__dir__, 'tag_palette_dialog.html').freeze

        def initialize(service)
          @service = service
        end

        def show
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
              dialog_title: 'Apply Palette by Tag',
              preferences_key: 'ULOL.RMHelper.TagPaletteDialog',
              width: WIDTH,
              height: HEIGHT,
              min_width: 720,
              min_height: 460,
              resizable: true,
              style: ::UI::HtmlDialog::STYLE_WINDOW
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
          dlg.add_action_callback('applyPalette') do |_context, json|
            result = @service.apply_assignments(JSON.parse(json)) do |completed, total|
              call_dialog('receiveProgress', { completed: completed, total: total })
            rescue StandardError
              nil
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
          call_dialog('receivePayload', @service.payload)
        end

        def call_dialog(fn, payload)
          @dialog.execute_script("#{fn}(#{JSON.generate(payload)})") if @dialog
        end
      end
    end
  end
end
