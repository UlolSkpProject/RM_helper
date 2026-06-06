# encoding: UTF-8

module ULOL
  module RMHelper
    module UI
      class ColorDialog
        WIDTH = 680
        HEIGHT = 580
        TITLEBAR_ALLOWANCE = 44

        def initialize(catalog, service)
          @catalog = catalog
          @service = service
        end

        def show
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
              dialog_title: 'RM Color Helper',
              preferences_key: 'ULOL.RMHelper.ColorDialog',
              scrollable: false,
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
          dlg.add_action_callback('resizeToContent') do |_context, height|
            width, = dlg.get_size
            dlg.set_size(width || WIDTH, [[height.to_i + TITLEBAR_ALLOWANCE, 260].max, HEIGHT].min)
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
                :root {
                  --bg:        #f4f6f9;
                  --surface:   #ffffff;
                  --border:    #e0e4eb;
                  --text-1:    #14202e;
                  --text-2:    #5a6473;
                  --text-3:    #9aa0aa;
                  --accent:    #1f6feb;
                  --success:   #1a7f4b;
                  --error:     #b91c1c;
                  --radius-md: 8px;
                  --radius-lg: 12px;
                  --radius-pill: 99px;
                }
                * { box-sizing: border-box; }
                body {
                  margin: 0;
                  display: flex;
                  flex-direction: column;
                  height: 100vh;
                  overflow: hidden;
                  color: var(--text-1);
                  background: var(--bg);
                  font-family: "Apple SD Gothic Neo", "Malgun Gothic", -apple-system, sans-serif;
                  font-size: 13px;
                  -webkit-font-smoothing: antialiased;
                }
                ::-webkit-scrollbar { width: 4px; }
                ::-webkit-scrollbar-track { background: transparent; }
                ::-webkit-scrollbar-thumb { background: #c5ccd6; border-radius: 2px; }
                ::-webkit-scrollbar-thumb:hover { background: #a0aab6; }
                .toolbar {
                  display: flex;
                  align-items: center;
                  gap: 8px;
                  padding: 10px 14px;
                  background: var(--surface);
                  border-bottom: 1px solid var(--border);
                  flex-shrink: 0;
                }
                .tab-strip {
                  display: flex;
                  gap: 3px;
                  flex: 1;
                }
                .tab {
                  padding: 5px 14px;
                  border-radius: var(--radius-pill);
                  border: 1px solid var(--border);
                  background: transparent;
                  color: var(--text-2);
                  cursor: pointer;
                  font: inherit;
                  font-size: 12px;
                  font-weight: 700;
                  transition: background 0.12s, color 0.12s, border-color 0.12s;
                }
                .tab.active {
                  background: var(--text-1);
                  color: var(--surface);
                  border-color: var(--text-1);
                }
                .btn-ghost {
                  padding: 5px 12px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: transparent;
                  color: var(--text-2);
                  cursor: pointer;
                  flex-shrink: 0;
                  font: inherit;
                  font-size: 12px;
                  font-weight: 600;
                  white-space: nowrap;
                }
                .btn-ghost:hover { background: var(--bg); }
                .status {
                  min-width: 0;
                  overflow: hidden;
                  flex-shrink: 1;
                  font-size: 11px;
                  opacity: 0;
                  text-overflow: ellipsis;
                  transition: opacity 0.2s ease;
                  white-space: nowrap;
                }
                .status.show { opacity: 1; }
                .status.ok { color: var(--success); }
                .status.error { color: var(--error); }
                .controls {
                  display: flex;
                  gap: 6px;
                  padding: 8px 14px;
                  background: var(--surface);
                  border-bottom: 1px solid var(--border);
                  flex-shrink: 0;
                }
                .search-wrap {
                  position: relative;
                  flex: 1;
                }
                .search-wrap i {
                  position: absolute;
                  left: 10px;
                  top: 50%;
                  color: var(--text-3);
                  font-style: normal;
                  pointer-events: none;
                  transform: translateY(-50%);
                }
                .search-wrap i::before { content: '⌕'; }
                .search-wrap input {
                  width: 100%;
                  height: 30px;
                  padding: 0 10px 0 30px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: var(--bg);
                  color: var(--text-1);
                  font: inherit;
                  font-size: 12px;
                }
                .search-wrap input:focus {
                  outline: none;
                  border-color: #93b4d8;
                  background: var(--surface);
                }
                .sort-select {
                  height: 30px;
                  padding: 0 8px;
                  border-radius: var(--radius-md);
                  border: 1px solid var(--border);
                  background: var(--bg);
                  color: var(--text-2);
                  cursor: pointer;
                  flex-shrink: 0;
                  font: inherit;
                  font-size: 12px;
                }
                .grid-wrap {
                  flex: 1;
                  overflow-y: auto;
                  padding: 12px 14px;
                  background: var(--bg);
                }
                .patch-grid {
                  display: grid;
                  grid-template-columns: repeat(auto-fill, minmax(86px, 1fr));
                  gap: 4px;
                }
                .patch {
                  position: relative;
                  display: flex;
                  flex-direction: column;
                  align-items: flex-start;
                  justify-content: flex-end;
                  aspect-ratio: 16 / 9;
                  padding: 7px;
                  border: 1.5px solid rgba(0,0,0,0.82);
                  border-radius: var(--radius-lg);
                  cursor: pointer;
                  overflow: hidden;
                  text-align: left;
                  transition: transform 0.1s ease, border-color 0.12s ease;
                }
                .patch:hover { transform: scale(1.05); }
                .patch.active {
                  border-color: var(--text-1);
                  transform: scale(1.05);
                }
                .patch-name {
                  position: relative;
                  z-index: 1;
                  display: -webkit-box;
                  width: 100%;
                  overflow: hidden;
                  font-size: 11px;
                  font-weight: 600;
                  line-height: 1.25;
                  word-break: keep-all;
                  -webkit-box-orient: vertical;
                  -webkit-line-clamp: 2;
                }
                .back-pip {
                  position: absolute;
                  top: 7px;
                  right: 7px;
                  z-index: 1;
                  width: 14px;
                  height: 14px;
                  border-radius: 50%;
                  border: 1.5px solid rgba(255,255,255,0.75);
                  flex-shrink: 0;
                }
                .empty-msg {
                  grid-column: 1 / -1;
                  padding: 40px 0;
                  color: var(--text-3);
                  font-size: 13px;
                  text-align: center;
                }
                .footer {
                  display: flex;
                  align-items: stretch;
                  min-height: 64px;
                  background: var(--surface);
                  border-top: 1px solid var(--border);
                  flex-shrink: 0;
                  overflow: hidden;
                }
                .footer-info {
                  flex: 1;
                  display: flex;
                  flex-direction: column;
                  justify-content: center;
                  gap: 3px;
                  padding: 10px 14px;
                  min-width: 0;
                }
                .footer-swatch-row {
                  display: flex;
                  align-items: center;
                  gap: 7px;
                  min-width: 0;
                }
                .footer-swatch {
                  width: 18px;
                  height: 18px;
                  border-radius: 4px;
                  border: 1.5px solid rgba(0,0,0,0.12);
                  flex-shrink: 0;
                }
                .footer-name {
                  overflow: hidden;
                  color: var(--text-1);
                  font-size: 14px;
                  font-weight: 700;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                }
                .footer-meta {
                  overflow: hidden;
                  padding-left: 25px;
                  color: var(--text-3);
                  font-size: 11px;
                  text-overflow: ellipsis;
                  white-space: nowrap;
                }
                .btn-apply {
                  width: 96px;
                  flex-shrink: 0;
                  border: none;
                  border-left: 1px solid var(--border);
                  border-radius: 0;
                  background: var(--text-1);
                  color: var(--surface);
                  cursor: pointer;
                  font: inherit;
                  font-size: 13px;
                  font-weight: 700;
                  transition: opacity 0.15s;
                }
                .btn-apply:hover:not(:disabled) { opacity: 0.80; }
                .btn-apply:disabled {
                  opacity: 0.22;
                  cursor: not-allowed;
                }
              </style>
            </head>
            <body>
              <div class="toolbar">
                <div id="groupTabs" class="tab-strip"></div>
                <button id="createAll" class="btn-ghost">재질 일괄 생성</button>
                <div id="status" class="status"></div>
              </div>
              <div class="controls">
                <div class="search-wrap">
                  <i class="ti ti-search" aria-hidden="true"></i>
                  <input id="searchInput" type="search" placeholder="공간명 또는 재질명 검색">
                </div>
                <select id="sortSelect" class="sort-select">
                  <option value="default">기본</option>
                  <option value="asc">오름차순</option>
                  <option value="desc">내림차순</option>
                </select>
              </div>
              <main class="grid-wrap">
                <div id="patchGrid" class="patch-grid"></div>
              </main>
              <footer class="footer">
                <div id="selectionInfo" class="footer-info"></div>
                <button id="applyButton" class="btn-apply" disabled>적용하기</button>
              </footer>
              <script>
                const state = {
                  groups: [],
                  group: null,
                  entry: null,
                  query: '',
                  sort: 'default',
                  statusTimer: null,
                  requestedHeight: 0
                };
                const toolbar = document.querySelector('.toolbar');
                const controls = document.querySelector('.controls');
                const gridWrap = document.querySelector('.grid-wrap');
                const footer = document.querySelector('.footer');
                const groupTabs = document.getElementById('groupTabs');
                const searchInput = document.getElementById('searchInput');
                const sortSelect = document.getElementById('sortSelect');
                const patchGrid = document.getElementById('patchGrid');
                const selectionInfo = document.getElementById('selectionInfo');
                const applyButton = document.getElementById('applyButton');
                const statusEl = document.getElementById('status');

                function currentGroup() {
                  return state.groups.find((group) => group.name === state.group) || state.groups[0];
                }

                function currentEntry() {
                  const group = currentGroup();
                  if (!group) return null;
                  const entries = filteredEntries(group);
                  return entries.find((entry) => entry.name === state.entry) || entries[0] || null;
                }

                function filteredEntries(group) {
                  if (!group) return [];

                  const query = state.query.trim().toLowerCase();
                  let entries = group.entries.filter((entry) => {
                    if (!query) return true;
                    return searchableText(entry).includes(query);
                  });

                  if (state.sort === 'asc') {
                    entries = entries.slice().sort((a, b) => a.name.localeCompare(b.name, 'ko'));
                  } else if (state.sort === 'desc') {
                    entries = entries.slice().sort((a, b) => b.name.localeCompare(a.name, 'ko'));
                  }

                  return entries;
                }

                function searchableText(entry) {
                  const faces = Object.values(entry.faces || {});
                  const materialNames = faces.map((face) => face.material_name || '').join(' ');
                  return `${entry.name} ${materialNames}`.toLowerCase();
                }

                function render() {
                  const group = currentGroup();
                  state.group = group ? group.name : null;
                  const entry = currentEntry();
                  state.entry = entry ? entry.name : null;
                  const entries = filteredEntries(group);

                  groupTabs.innerHTML = state.groups.map((item) =>
                    `<button class="tab${item.name === state.group ? ' active' : ''}" data-group="${escapeHtml(item.name)}">${escapeHtml(item.name)}</button>`
                  ).join('');
                  searchInput.value = state.query;
                  sortSelect.value = state.sort;

                  patchGrid.innerHTML = entries.map((item) => patchMarkup(item)).join('');
                  if (group && entries.length === 0) {
                    patchGrid.innerHTML = '<div class="empty-msg">검색 결과가 없습니다.</div>';
                  }

                  const activePatch = patchGrid.querySelector('.patch.active');
                  if (activePatch) activePatch.scrollIntoView({ block: 'nearest' });
                  renderSelection(entry);
                  requestDialogHeight();
                }

                function patchMarkup(entry) {
                  const front = entry.faces.frontface;
                  const back = entry.faces.backface;
                  const textColor = readableTextColor(front);
                  return `
                    <button class="patch${entry.name === state.entry ? ' active' : ''}" data-entry="${escapeHtml(entry.name)}" style="background:${front.hex}; color:${textColor}">
                      <span class="patch-name">${escapeHtml(entry.name)}</span>
                      ${back ? `<span class="back-pip" style="background:${back.hex}"></span>` : ''}
                    </button>
                  `;
                }

                function renderSelection(entry) {
                  if (!entry) {
                    selectionInfo.innerHTML = '<span style="font-size:13px; color:var(--text-3)">패치를 선택하세요</span>';
                    applyButton.disabled = true;
                    return;
                  }

                  applyButton.disabled = false;
                  selectionInfo.innerHTML = `
                    <div class="footer-swatch-row">
                      <span class="footer-swatch" style="background:${entry.faces.frontface.hex}"></span>
                      ${entry.faces.backface ? `<span class="footer-swatch" style="background:${entry.faces.backface.hex}; margin-left:-8px; border-color:var(--surface)"></span>` : ''}
                      <span class="footer-name">${escapeHtml(entry.name)}</span>
                    </div>
                    <div class="footer-meta">${footerMeta(entry)}</div>
                  `;
                }

                function footerMeta(entry) {
                  const front = entry.faces.frontface;
                  const back = entry.faces.backface;
                  return back ? `Front ${front.hex} · Back ${back.hex}` : `${front.hex} · ${escapeHtml(front.material_name || '기본재질')}`;
                }

                function readableTextColor(face) {
                  const br = (face.red * 299 + face.green * 587 + face.blue * 114) / 1000;
                  return br >= 145 ? 'rgba(0,0,0,0.75)' : 'rgba(255,255,255,0.92)';
                }

                function requestDialogHeight() {
                  setTimeout(() => {
                    const gridStyle = getComputedStyle(gridWrap);
                    const gridPadding = parseFloat(gridStyle.paddingTop) + parseFloat(gridStyle.paddingBottom);
                    const desiredHeight = Math.ceil(
                      toolbar.offsetHeight +
                      controls.offsetHeight +
                      footer.offsetHeight +
                      patchGrid.scrollHeight +
                      gridPadding
                    );
                    if (Math.abs(desiredHeight - state.requestedHeight) < 2) return;

                    state.requestedHeight = desiredHeight;
                    sketchup.resizeToContent(desiredHeight);
                  }, 0);
                }

                function clearStatus() {
                  clearTimeout(state.statusTimer);
                  statusEl.textContent = '';
                  statusEl.className = 'status';
                }

                function escapeHtml(value) {
                  return String(value).replace(/[&<>"']/g, (ch) => ({
                    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
                  }[ch]));
                }

                function applySelected() {
                  if (!state.entry || applyButton.disabled) return;
                  applyButton.disabled = true;
                  sketchup.applyColor(JSON.stringify({
                    group: state.group,
                    entry: state.entry
                  }));
                }

                groupTabs.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-group]');
                  if (!button) return;
                  clearStatus();
                  state.group = button.dataset.group;
                  state.entry = null;
                  render();
                });

                searchInput.addEventListener('input', () => {
                  clearStatus();
                  state.query = searchInput.value;
                  state.entry = null;
                  render();
                });

                sortSelect.addEventListener('change', () => {
                  clearStatus();
                  state.sort = sortSelect.value;
                  state.entry = null;
                  render();
                });

                patchGrid.addEventListener('click', (event) => {
                  const button = event.target.closest('button[data-entry]');
                  if (!button) return;
                  clearStatus();
                  state.entry = button.dataset.entry;
                  render();
                });

                patchGrid.addEventListener('dblclick', (event) => {
                  const button = event.target.closest('button[data-entry]');
                  if (!button) return;
                  clearStatus();
                  state.entry = button.dataset.entry;
                  render();
                  applySelected();
                });

                applyButton.addEventListener('click', () => {
                  applySelected();
                });

                document.getElementById('createAll').addEventListener('click', () => {
                  clearStatus();
                  sketchup.createAll(state.group);
                });

                window.addEventListener('resize', () => {
                  state.requestedHeight = 0;
                  requestDialogHeight();
                });

                window.RMColorHelper = {
                  init(payload) {
                    state.groups = payload.groups || [];
                    if (!state.group && state.groups[0]) state.group = state.groups[0].name;
                    render();
                  },
                  showResult(result) {
                    applyButton.disabled = false;
                    clearTimeout(state.statusTimer);
                    statusEl.textContent = result.message || '';
                    statusEl.className = `status show ${result.ok ? 'ok' : 'error'}`;
                    if (result.ok) {
                      state.statusTimer = setTimeout(() => {
                        statusEl.textContent = '';
                        statusEl.className = 'status';
                      }, 4000);
                    }
                    render();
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
