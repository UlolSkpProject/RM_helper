# encoding: UTF-8

module ULOL
  module RMHelper
    module UI
      class ColorDialog
        WIDTH = 680
        HEIGHT = 520

        def initialize(catalog, service)
          @catalog = catalog
          @service = service
        end

        def show
          dialog.show
          push_payload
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
              dialog_title: 'RM Color Helper',
              preferences_key: 'ULOL.RMHelper.ColorDialog',
              scrollable: true,
              resizable: true,
              width: WIDTH,
              height: HEIGHT,
              style: ::UI::HtmlDialog::STYLE_DIALOG
            )
            dlg.set_html(html)
            register_callbacks(dlg)
            dlg
          end
        end

        def register_callbacks(dlg)
          dlg.add_action_callback('ready') { push_payload }
          dlg.add_action_callback('createAll') do |_context, group_name|
            send_result(@service.create_all(group_name.to_s))
          end
          dlg.add_action_callback('applyColor') do |_context, json|
            payload = JSON.parse(json)
            send_result(
              @service.apply(
                payload['group'],
                payload['entry']
              )
            )
          end
        end

        def push_payload
          execute("window.RMColorHelper.init(#{JSON.generate(@catalog.payload)})")
        end

        def send_result(result)
          execute("window.RMColorHelper.showResult(#{JSON.generate(result)})")
        end

        def execute(script)
          @dialog.execute_script(script) if @dialog
        end

        def html
          <<~HTML
            <!doctype html>
            <html lang="ko">
            <head>
              <meta charset="utf-8">
              <style>
                * { box-sizing: border-box; }
                body {
                  margin: 0;
                  font-family: "Malgun Gothic", "Apple SD Gothic Neo", sans-serif;
                  font-size: 13px;
                  color: #172033;
                  background: #f6f7f9;
                }
                .toolbar {
                  position: sticky;
                  top: 0;
                  z-index: 1;
                  display: grid;
                  grid-template-columns: 1fr auto;
                  gap: 8px;
                  padding: 12px;
                  background: #ffffff;
                  border-bottom: 1px solid #d8dde6;
                }
                select, button {
                  height: 34px;
                  border: 1px solid #cbd3df;
                  border-radius: 6px;
                  background: #ffffff;
                  color: #172033;
                  font: inherit;
                }
                select { width: 100%; padding: 0 30px 0 10px; }
                button {
                  min-width: 118px;
                  padding: 0 12px;
                  cursor: pointer;
                }
                button.primary {
                  border-color: #2368b7;
                  background: #2368b7;
                  color: #ffffff;
                }
                .content {
                  display: grid;
                  grid-template-columns: minmax(210px, 260px) 1fr;
                  min-height: calc(100vh - 59px);
                }
                .list {
                  border-right: 1px solid #d8dde6;
                  background: #ffffff;
                  overflow-y: auto;
                }
                .item {
                  display: grid;
                  grid-template-columns: 22px 1fr;
                  gap: 8px;
                  align-items: center;
                  width: 100%;
                  min-height: 38px;
                  padding: 7px 12px;
                  border: 0;
                  border-bottom: 1px solid #edf0f4;
                  border-radius: 0;
                  text-align: left;
                }
                .item.active { background: #eaf2fb; }
                .swatch {
                  width: 20px;
                  height: 20px;
                  border: 1px solid rgba(0,0,0,0.2);
                  border-radius: 4px;
                }
                .detail { padding: 14px; }
                .title {
                  margin: 0 0 12px;
                  font-size: 18px;
                  font-weight: 700;
                }
                .variants {
                  display: grid;
                  gap: 10px;
                }
                .face-row {
                  display: grid;
                  grid-template-columns: 42px 1fr auto;
                  gap: 10px;
                  align-items: center;
                  padding: 10px;
                  border: 1px solid #d8dde6;
                  border-radius: 6px;
                  background: #ffffff;
                }
                .face-row .swatch {
                  width: 38px;
                  height: 38px;
                }
                .meta {
                  display: grid;
                  gap: 4px;
                }
                .name { font-weight: 700; }
                .rgb { color: #5f6b7a; }
                .status {
                  min-height: 28px;
                  padding: 8px 12px;
                  color: #5f6b7a;
                }
                .status.error { color: #b42318; }
                .status.ok { color: #16703c; }
              </style>
            </head>
            <body>
              <div class="toolbar">
                <select id="groupSelect"></select>
                <button id="createAll">전체 재질 생성</button>
              </div>
              <div class="content">
                <div id="entryList" class="list"></div>
                <main class="detail">
                  <h1 id="entryTitle" class="title"></h1>
                  <div id="variants" class="variants"></div>
                  <div id="status" class="status"></div>
                </main>
              </div>
              <script>
                const state = { groups: [], group: null, entry: null };
                const groupSelect = document.getElementById('groupSelect');
                const entryList = document.getElementById('entryList');
                const entryTitle = document.getElementById('entryTitle');
                const variants = document.getElementById('variants');
                const statusEl = document.getElementById('status');

                function currentGroup() {
                  return state.groups.find((group) => group.name === state.group) || state.groups[0];
                }

                function currentEntry() {
                  const group = currentGroup();
                  if (!group) return null;
                  return group.entries.find((entry) => entry.name === state.entry) || group.entries[0];
                }

                function render() {
                  const group = currentGroup();
                  state.group = group ? group.name : null;
                  const entry = currentEntry();
                  state.entry = entry ? entry.name : null;

                  groupSelect.innerHTML = state.groups.map((item) =>
                    `<option value="${escapeHtml(item.name)}"${item.name === state.group ? ' selected' : ''}>${escapeHtml(item.name)}</option>`
                  ).join('');

                  entryList.innerHTML = group.entries.map((item) => {
                    const color = item.faces.frontface;
                    return `<button class="item${item.name === state.entry ? ' active' : ''}" data-entry="${escapeHtml(item.name)}">
                      <span class="swatch" style="background:${color.hex}"></span>
                      <span>${escapeHtml(item.name)}</span>
                    </button>`;
                  }).join('');

                  entryTitle.textContent = entry ? entry.name : '';
                  variants.innerHTML = faceRows(entry).join('') + `
                    <div class="face-row">
                      <span></span>
                      <div class="meta">
                        <span class="name">선택 객체</span>
                        <span class="rgb">Face 앞면/뒷면 재질을 적용합니다.</span>
                      </div>
                      <button class="primary" data-apply="true">적용</button>
                    </div>
                  `;
                }

                function faceRows(entry) {
                  return ['frontface', 'backface'].filter((faceKey) => entry.faces[faceKey]).map((faceKey) => {
                    const color = entry.faces[faceKey];
                    const label = faceKey === 'frontface' ? 'Front Face' : 'Back Face';
                    return `
                    <div class="face-row">
                      <span class="swatch" style="background:${color.hex}"></span>
                      <div class="meta">
                        <span class="name">${label} · ${escapeHtml(color.material_name || '이름 없음')}</span>
                        <span class="rgb">${color.red}, ${color.green}, ${color.blue} · ${color.hex}</span>
                      </div>
                      <span></span>
                    </div>
                    `;
                  });
                }

                function escapeHtml(value) {
                  return String(value).replace(/[&<>"']/g, (ch) => ({
                    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
                  }[ch]));
                }

                groupSelect.addEventListener('change', () => {
                  state.group = groupSelect.value;
                  state.entry = null;
                  render();
                });

                entryList.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-entry]');
                  if (!button) return;
                  state.entry = button.dataset.entry;
                  render();
                });

                variants.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-apply]');
                  if (!button) return;
                  sketchup.applyColor(JSON.stringify({
                    group: state.group,
                    entry: state.entry
                  }));
                });

                document.getElementById('createAll').addEventListener('click', () => {
                  sketchup.createAll(state.group);
                });

                window.RMColorHelper = {
                  init(payload) {
                    state.groups = payload.groups || [];
                    if (!state.group && state.groups[0]) state.group = state.groups[0].name;
                    render();
                  },
                  showResult(result) {
                    statusEl.textContent = result.message || '';
                    statusEl.className = `status ${result.ok ? 'ok' : 'error'}`;
                  }
                };

                sketchup.ready();
              </script>
            </body>
            </html>
          HTML
        end
      end
    end
  end
end
